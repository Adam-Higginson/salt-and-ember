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
	{
		float curve = kind == 0 ? .72 : .32;
		p = sign(p) * pow(abs(p), vec3(curve));
		if (kind == 0) {
			p *= 1.0 + .054*sin(p.y*9.0+p.z*4.0)*sin(p.x*7.0) + .03*cos(p.x*19.0+p.y*17.0);
		} else if (kind == 1) {
			p.y += .075*sin(4.0*p.x + p.z) - .16*p.x*p.x;
			p.z += .12*sin(p.x*8.0+p.y*2.0) + .07*sin(15.0*p.x-p.y*3.0);
		}
		if (kind != 2) {
			p.xy *= 1.0 + squeeze * .065;
			p.z *= 1.0 - squeeze * .25;
		}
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
		float muck = smoothstep(.52,.9,used) * (.66 + .32*hash(floor(grid*1.6)));
		col = mix(col, vec3(.075,.032,.009)*(1.0-hole), muck) + .14*muck*shine;
	} else if (kind == 2) {
		float grain = sin(p.y*28.+sin(p.x*5.)*1.4+p.x*2.);
		col = vec3(.46,.156,.043)*(.83+.14*grain+.11*hash(floor(p*60.)));
		col += .14*shine;
		col *= 1.-.45*used;
	} else {
		float stripe = abs(p.x+.67);
		col = (stripe < .074 || abs(stripe-.16)<.019) ? vec3(.6,.056,.034) : vec3(.94,.78,.56);
		col *= (.93+.06*sin(100.*p.x)+.05*sin(98.*p.y))*(1.-used*.59);
	}
	ALBEDO = col * max(.28,light) + .02;
}
