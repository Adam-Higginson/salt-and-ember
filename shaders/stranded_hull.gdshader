shader_type spatial;
render_mode cull_disabled;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 stain : source_color;
uniform mat4 to_boat;
uniform bool split = true;
uniform bool leak = true;
varying vec3 p;
void vertex() {
	p = (to_boat * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 col = texture(timber,UV).rgb * stain.rgb;
	if (p.x > 0.38) {
		float tooth = fract(sin(floor(p.y*73.0)*9.73)*1345.7);
		float extent = 0.34 - abs(p.y-0.076)*1.51 + 0.094*(tooth-0.5);
		float cut = abs(p.z+0.61) - extent;
		if (split && abs(p.y-0.076)<0.095) {
			if (cut < 0.0) {discard;}
			col = mix(vec3(0.84,0.39,0.13),col,smoothstep(0.0,0.048,cut));
		}
		float seam = abs(p.y+0.026-0.018*p.z-0.005*sin(24.0*p.z));
		if (leak && p.z > 0.19 && p.z < 1.10) {
			col *= mix(0.09,1.0,smoothstep(0.011,0.023,seam));
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.74;
}
