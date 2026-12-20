shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int kind;
uniform float used;
uniform float squeeze;
varying vec3 local;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1099,.1131,.1371));
	a += dot(a, a.yzx + 19.71);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	vec3 p = VERTEX;
	if (kind != 2) {
		float curve = kind == 0 ? .72 : (kind == 1 ? .43 : .32);
		p = sign(p) * pow(abs(p), vec3(curve));
		if (kind == 0) {
			p *= 1.0 + .054*sin(p.y*9.0+p.z*4.0)*sin(p.x*7.0) + .03*cos(p.x*19.0+p.y*17.0);
		} else if (kind == 3) {
			p.y += .075*sin(4.0*p.x + p.z) - .16*p.x*p.x;
			p.z += .12*sin(p.x*8.0+p.y*2.0) + .07*sin(15.0*p.x-p.y*3.0);
		}
		p.xy *= 1.0 + squeeze * .065;
		p.z *= 1.0 - squeeze * .25;
		VERTEX = p;
	}
	local = p;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (n.z < 0.0) n = -n;
	vec2 p = local.xy;
	vec3 col;
	float light = .58 + .46*dot(n,normalize(vec3(-.5,.7,.68)));
	float shine = pow(max(0.,dot(n,normalize(vec3(-.35,.35,1.0)))),16.);
	if (kind == 0) {
		vec2 grid = p*7. + local.z*.95;
		vec2 centre = .25 + .5*vec2(hash(floor(grid)), hash(floor(grid)+4.));
		vec2 cell = (fract(grid)-centre) / (.105+.18*hash(floor(grid)-7.));
		float hole = 1. - smoothstep(.45,1.2,length(cell));
		col = mix(vec3(.94,.49,.086),vec3(.26,.107,.025),used);
		col *= .77 + .46*hash(floor(grid*4.));
		col *= 1. - hole*.82;
		col += vec3(.26,.16,.045)*smoothstep(.5,1.,cell.y)*(1.-smoothstep(.9,1.5,length(cell)));
	} else if (kind == 1) {
		col = vec3(.95,.79,.48) + .018*sin(22.*p.y+sin(p.x*6.));
		float stamp = abs(length(p*vec2(1.38,1.))-.49);
		col *= .73 + .27*smoothstep(.015,.055,stamp);
		col += .38*shine;
	} else if (kind == 3) {
		float stripe = abs(p.x+.67);
		col = (stripe < .074 || abs(stripe-.16)<.019) ? vec3(.6,.056,.034) : vec3(.94,.78,.56);
		col *= (.93+.06*sin(100.*p.x)+.05*sin(98.*p.y))*(1.-used*.59);
	} else {
		col = vec3(.055,.245,.29);
		if (abs(abs(p.y)-.46)<.054 || abs(p.y)<.035) col = vec3(.91,.67,.35);
		col += .32*shine;
	}
	ALBEDO = col * max(.28,light) + .02;
}
