shader_type spatial;
render_mode cull_disabled;

uniform bool amber = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float sprig(vec2 p) {
	float stem = abs(p.x - 0.24*p.y);
	float veins = abs(fract((p.y - stem*0.7)*10.0)-0.5);
	float edge = 0.2 * sin(clamp(p.y,0.,1.)*3.14159);
	float blade = (1.-smoothstep(0.12,0.24,veins+stem*0.4))*(1.-smoothstep(edge,edge+0.02,stem));
	return max(blade,1.-smoothstep(0.008,0.018,stem))*step(0.,p.y)*step(p.y,1.);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL,VIEW)),2.);
	float h = clamp(local.y/(amber ? 0.17 : 0.25),0.,1.);
	vec3 base = amber ? vec3(0.64,0.136,0.005) : vec3(0.028,0.44,0.39);
	float sand = fract(sin(dot(floor(local.xy*750.),vec2(12.99,78.23))) * 43758.);
	vec3 light = base * (0.58+0.56*h+0.08*sand);
	if (amber) {
		vec2 p = (local.xy - vec2(-0.045,0.01)) * 7.2;
		float fern = max(sprig(p),sprig(mat2(vec2(.85,.53),vec2(-.53,.85))*p*1.4));
		light *= 1.0-0.93*fern;
	}
	light *= mix(0.32,1.,smoothstep(0.,0.43,h));
	ALBEDO = mix(light,vec3(1.0,0.96,0.77),rim*(amber ? 0.31 : 0.68));
	EMISSION = light*(0.25+0.8*pow(1.-h,3.))+rim*0.15;
	ROUGHNESS = amber ? 0.23 : 0.59;
	SPECULAR = 0.54;
}
