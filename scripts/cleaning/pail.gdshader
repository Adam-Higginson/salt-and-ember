shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int part;
uniform float fill;
uniform float tilt;
uniform float grime;
uniform float bloom;
uniform float ripple;
varying vec3 p;

float noise2(vec2 v) {
	vec3 a = fract(v.xyx * vec3(.1099,.1131,.1371));
	a += dot(a, a.yzx + 19.71);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	if (part == 3) {
		float radius = length(VERTEX.xz);
		float waves = sin(23.0*radius - TIME*9.) * ripple;
		float slope = tan(tilt*1.36) + pow(tilt, 5.) * 10. * (1.-fill);
		float level = mix(-.69,.49,fill);
		// The surface stays level as the rim tips forward. The last pool hugs the lip.
		level = min(level, .75 - slope * .934);
		float edge = smoothstep(.65,.94,VERTEX.z);
		VERTEX.y = level + slope*VERTEX.z + (1.-edge)*(.018*sin(TIME*3.1 + VERTEX.x*6.) + .035*waves);
	}
	p = VERTEX;
}

void fragment() {
	float a = atan(p.x,p.z);
	float staves = a * 3.1831 + .5;
	float depth = smoothstep(-.8,.76,p.y);
	float lit = .57 + .26*cos(a+.8) + .12*depth;
	vec3 wood = vec3(.43,.166,.05);
	vec3 col;
	if (part == 3) {
		float r = length(p.xz);
		if (r > .935 || p.y < -.685 || p.y > .76) discard;
		vec2 flow = p.xz + .028*sin(p.zx*9.0+TIME*2.);
		float haze = sin(flow.x*14.+TIME)*sin(flow.y*10.-TIME*.4);
		float cloud = 1. - smoothstep(.06,.62,length(flow+vec2(.07,.12)) + .12*haze);
		float murk = clamp(grime + cloud*bloom*1.4 + grime*.12*haze,0.,1.);
		col = mix(vec3(.075,.33,.36),vec3(.19,.096,.037),murk);
		col *= .66 + .41*smoothstep(-.9,.75,p.z);
		float rings = sin(36.*r-TIME*8.+haze+2.*sin(a*3.+TIME)*r);
		col += vec3(.1,.13,.12)*max(0.,rings)*ripple;
		col += vec3(.22,.18,.12)*smoothstep(.86,.935,r);
		vec2 cells = flow * 15.;
		float seed = noise2(floor(cells));
		vec2 offset = fract(cells)-.5 + .23*vec2(sin(seed*54.),cos(seed*21.));
		float d = length(offset);
		float foam = smoothstep(.5,.88,r) + .5*cloud;
		if (seed + foam > 1.08 && d < .28*seed+.09) {
			col += vec3(.66,.64,.52)*(.22 + .6*smoothstep(.17*seed,.28*seed+.08,d) + .4*max(0.,-offset.y));
		}
		col += vec3(.48,.47,.36)*smoothstep(.96,1.,sin(flow.y*19.+flow.x*5.+.55*haze))*smoothstep(.35,.8,-flow.x);
	} else if (part == 1) {
		float patina = noise2(floor(vec2(a*110.,p.y*180.)));
		col = vec3(.125,.09,.063)*(.8+.36*patina)*lit + vec3(.29,.22,.13)*pow(max(0.,cos(a+.56)),12.);
		col += vec3(.29,.18,.08)*smoothstep(.81,1.,abs(p.y)*16.);
	} else {
		float u = part == 2 ? p.x * 3.2 : staves;
		float v = part == 2 ? p.z : p.y;
		float grain = u*47.+2.*sin(v*4.+u*7.)+.9*sin(v*10.+u*3.);
		float g = .82 + .09*sin(grain) + .04*sin(grain*3.2) + .17*sin(3.*floor(u));
		g += .09*noise2(floor(vec2(u*66.,v*21.))) + .07*sin(u*11.+v*4.);
		col = wood*g*smoothstep(.0,.024,min(fract(u),1.-fract(u)));
		col *= part == 2 ? .53-.35*smoothstep(.48,.94,length(p.xz)) : lit;
		if (part == 0 && dot(VIEW,NORMAL)<0.) col *= .4+.56*depth;
		if (part == 4) col += vec3(.16,.08,.025);
	}
	ALBEDO = col;
}
