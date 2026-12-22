shader_type canvas_item;
// One of the legend's pictures (#851), with its fire, water and fog stirring like a print come to life.
uniform float t;
uniform vec4 flame;    // the fire's box; its foot holds still
uniform vec4 glint_a;  // light on the water
uniform vec4 glint_b;
uniform vec4 fog_a;    // painted fog that breathes
uniform vec4 fog_b;
uniform float sea = 830.0;
uniform vec4 quiet = vec4(400.0, 800.0, 1240.0, 990.0);  // no strokes here: the words go over it
uniform float dark = -1.0;   // when the lit windows start going out
uniform vec4 lost[4];        // the people in the fog: a box each
uniform vec4 gone;           // and how far each has faded
const vec2 SIZE = vec2(1672.0, 941.0);
float box(vec2 p, vec4 b, float s) {
	if (b.z <= b.x) { return 0.0; }
	vec2 q = smoothstep(b.xy, b.xy + s, p) * (1.0 - smoothstep(b.zw - s, b.zw, p));
	return q.x * q.y;
}
void fragment() {
	vec2 p = UV * SIZE;
	vec2 o = vec2(0.0);
	float h = clamp((flame.w - 20.0 - p.y) / 100.0, 0.0, 1.0);
	float f = box(p, flame, 14.0) * h;
	o.x += f * (9.0 * sin(p.y * 0.055 + t * 7.0) + 5.0 * sin(p.y * 0.11 + t * 11.3));
	o.y += f * 5.0 * sin(t * 8.7 + p.x * 0.05);
	float g = box(p, glint_a, 26.0) + box(p, glint_b, 30.0) * 0.6;
	o.x += g * 8.0 * sin(p.y * 0.16 + t * 2.6);
	float fog = box(p, fog_a, 70.0) + box(p, fog_b, 70.0);
	o += fog * vec2(10.0 * sin(p.y * 0.013 + t * 0.9), 6.0 * sin(p.x * 0.011 + t * 1.1));
	float s = smoothstep(sea, sea + 30.0, p.y);
	o += s * vec2(7.0 * sin(p.y * 0.05 + t * 1.1), 3.0 * sin(p.x * 0.008 + t * 1.4));
	vec3 c = texture(TEXTURE, clamp((p + o) / SIZE, vec2(0.001), vec2(0.999))).rgb;
	c = mix(c, min(c, vec3(0.15, 0.22, 0.36)), box(p, quiet, 24.0));
	float gold = smoothstep(0.25, 0.55, c.r - c.b);
	if (flame.z > 0.0) {
		vec2 fire = vec2((flame.x + flame.z) * 0.5, flame.w - 60.0);
		c *= 1.0 + gold * smoothstep(620.0, 80.0, distance(p, fire)) * (0.10 * sin(t * 9.0) + 0.07 * sin(t * 14.3));
	}
	if (dark >= 0.0 && p.y < 640.0) {
		float when = dark + 2.6 * fract(sin(floor(p.x / 42.0) * 12.99) * 437.5);
		c = mix(c, vec3(0.15, 0.2, 0.34), smoothstep(0.38, 0.5, c.r - c.b) * step(when, t) * step(0.6, c.r));
	}
	vec3 violet = vec3(0.565, 0.455, 0.585);
	for (int i = 0; i < 4; i++) {
		float ink = smoothstep(0.02, 0.10, dot(violet - c, vec3(0.45, 0.45, 0.10)));
		c = mix(c, violet, ink * gone[i] * box(p, lost[i], 12.0));
	}
	COLOR = vec4(c, 1.0);
}
