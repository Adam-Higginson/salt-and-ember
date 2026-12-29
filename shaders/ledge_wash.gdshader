shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float arrival = 0.0;
varying float crest;
varying vec2 surface;
void vertex() {
	vec2 p = VERTEX.xz;
	float t = TIME * 2.2;
	float swell = sin(t - 2.3 * p.x + 0.65 * sin(p.y * 3.0));
	crest = smoothstep(0.35, 1.0, swell);
	float lip = smoothstep(-2.2,-0.35,p.x) * (1.0-smoothstep(1.12,2.4,p.x));
	VERTEX.y += lip * (0.432 - p.y * p.y * 0.18 + 0.055 * crest + arrival * 0.31)
		+ 0.035 * sin(t + 6.0*p.y + p.x);
	surface = p;
}
void fragment() {
	vec2 p = surface;
	float d = length(p * vec2(0.37, 0.62));
	float a = sin(13.0*p.x + 3.0*sin(p.y*7.0+TIME) - TIME*3.6);
	float b = sin(22.0*p.y + sin(18.0*p.x - TIME*2.0) + a);
	float lace = smoothstep(0.56,0.94,abs(a*b)) + smoothstep(0.84,1.0,crest) * 0.46;
	float rim = smoothstep(0.2,0.9,d);
	ALBEDO = mix(vec3(0.035,0.34,0.32),vec3(1.0,0.94,0.77),clamp(lace+0.43*rim,0.0,1.0));
	ALPHA = (1.0-smoothstep(0.34,1.0,d)) * clamp(0.29+lace,0.0,1.0);
}
