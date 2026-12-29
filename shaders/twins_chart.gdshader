shader_type spatial;
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic;
varying vec2 sheet;
void vertex() {
	sheet = VERTEX.xz / vec2(0.94,0.58);
}
void fragment() {
	vec2 p = sheet * vec2(1.62,1.0);
	vec2 a = (p + vec2(0.23,-0.04)) * vec2(0.82,1.0);
	vec2 b = (p - vec2(0.43,-0.17)) * vec2(0.8,1.25);
	float edge = min(length(a) - 0.245, length(b) - 0.117);
	edge += 0.029*sin(24.0*p.x + 15.0*p.y) + 0.017*cos(p.y*42.0) + 0.009*sin(97.0*p.x);
	vec3 col = mix(vec3(0.19,0.36,0.22),vec3(0.78,0.55,0.26),smoothstep(-0.17,-0.02,edge));
	col = mix(col,vec3(0.95,0.81,0.54),smoothstep(0.0,0.009,edge));
	float coast = min(abs(edge),abs(edge-0.042)*2.8);
	float route = length(vec2(fract(p.x*14.0)*0.071-0.035,p.y-0.072*cos(11.0*p.x)+0.015));
	if (p.x>0.0 && p.x<0.41) {coast = min(coast,route*0.75);}
	col = mix(vec3(0.17,0.083,0.044),col,smoothstep(0.004,0.013,coast));
	ALBEDO = col * (0.92 + 0.24*texture(paper,UV).rgb);
	ROUGHNESS = 0.87;
}
