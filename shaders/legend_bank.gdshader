shader_type canvas_item;
// The legend's bank of fog (#851): cut paper with a cream lip, resting on the sea, kept out by the light.
uniform float t;
uniform vec2 at;       // where the bank's corner sits, in the picture's pixels
uniform float stretch = 0.94;
uniform float shade = 1.0;
uniform bool light = false;
uniform float rest = 742.0;
const vec2 SIZE = vec2(1672.0, 941.0);
void fragment() {
	vec2 p = UV * SIZE;
	vec2 q = (p - at) / stretch;
	q += vec2(9.0 * sin(q.y * 0.014 + t * 1.2), 7.0 * sin(q.x * 0.010 + t * 1.5));
	// Past its right edge the bank mirrors, so it never runs out.
	q.x = q.x > SIZE.x - 1.0 ? 2.0 * (SIZE.x - 1.0) - q.x : q.x;
	q.y = clamp(q.y, 1.0, SIZE.y - 2.0);
	vec4 c = q.x < 1.0 ? vec4(0.0) : texture(TEXTURE, q / SIZE);
	// A carved cream lip along every tongue, so it reads as cut paper.
	float inside = 1.0;
	for (int i = 0; i < 8; i++) {
		vec2 d = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * 6.0;
		vec2 n = q + d;
		n.x = n.x > SIZE.x - 1.0 ? 2.0 * (SIZE.x - 1.0) - n.x : n.x;
		inside = min(inside, n.x < 1.0 ? 0.0 : texture(TEXTURE, vec2(n.x, clamp(n.y, 1.0, SIZE.y - 2.0)) / SIZE).a);
	}
	c.rgb = mix(vec3(0.98, 0.85, 0.70), c.rgb, inside);
	// The light keeps it out: the lit water, and the fire's rays.
	vec2 e = (p - vec2(588.0, 465.0)) / vec2(598.0, 309.0);
	float ang = atan(e.y, e.x);
	float lit = length(e) - 1.0 - 0.035 - 0.018 * sin(ang * 26.0 + t * 1.3);
	float fire = distance(p, vec2(935.0, 135.0)) - 205.0 - 9.0 * sin(atan(p.y - 135.0, p.x - 935.0) * 9.0 + t);
	float edge = light ? min(lit * 330.0, fire) : 999.0;
	// It rests on the sea with a carved edge.
	float foot = rest + 13.0 * sin(p.x * 0.012 + t * 0.8) + 6.0 * sin(p.x * 0.031 - t);
	edge = min(edge, foot - p.y);
	c.a *= smoothstep(0.0, 1.5, edge);
	c.rgb = mix(vec3(0.98, 0.85, 0.70), c.rgb, smoothstep(4.0, 5.5, edge));
	c.rgb *= shade;
	COLOR = c;
}
