shader_type canvas_item;
// How one of the legend's pictures gives way to the next (#851).
uniform sampler2D showing; // not TEXTURE: a new one there waits for a redraw (#1053)
uniform sampler2D next;
uniform int kind;      // 0 none, 1 dissolve, 2 fog comes over the hill, 3 the light opens
uniform float k;
uniform float t;
uniform vec2 from;     // the light it opens from
uniform float small;   // and how wide that light already is
const vec3 CREAM = vec3(0.98, 0.85, 0.70);
void fragment() {
	vec3 a = texture(showing, UV).rgb;
	vec3 b = texture(next, UV).rgb;
	vec2 p = UV * vec2(1280.0, 720.0);
	vec3 c = a;
	if (kind == 1) {
		c = mix(a, b, smoothstep(0.0, 1.0, k));
	} else if (kind == 2) {
		float far = p.y + (1280.0 - p.x) * 0.45 + 34.0 * sin(p.x * 0.012 + t * 1.5) + 16.0 * sin(p.x * 0.031 - t * 2.0);
		float e = k * 1420.0 - 60.0 - far;
		c = mix(a, b, smoothstep(0.0, 1.5, e));
		c = mix(c, CREAM, step(0.0, e) * (1.0 - smoothstep(7.0, 9.0, e)) * step(p.y, 470.0));
	} else if (kind == 3) {
		float r = mix(small, 1420.0, k * k * (3.0 - 2.0 * k));
		float e = r - distance(p, from);
		c = mix(a, b, smoothstep(0.0, 1.5, e) * (small > 0.0 ? smoothstep(0.0, 0.16, k) : 1.0));
		c = mix(c, vec3(0.83, 0.55, 0.13), step(0.0, e) * (1.0 - smoothstep(6.0, 7.5, e)) * smoothstep(0.0, 0.1, k));
	}
	COLOR = vec4(c, 1.0);
}
