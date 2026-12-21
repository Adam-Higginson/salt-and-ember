shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float seconds;
uniform float flash;
uniform float strike;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xy;
}

#include "res://shaders/spyglass_clouds.gdshaderinc"

// Each shelf rolls at a different depth. The sunset grazes the upper edge.
vec4 shelf(vec2 p, float index, float t, vec3 light) {
	float drift = .036*sin(.43*t+index);
	vec2 q = p-vec2(drift,.48*p.x);
	q.y += .11*(1.-smoothstep(-.41,-.06,p.x));
	float floor_line = q.y;
	float h = .354-.125*index;
	float cell = fract(3.55*q.x+.31*index+.5)-.5;
	vec2 centre = vec2(q.x-cell/3.55,h-.082);
	float size = .124+.026*sin(index*3.+q.x*17.);
	float bulge = size-length((q-centre)*vec2(.82,1.));
	q = curl(q,centre,.094,(2.45+.63*sin(t*.71))*(1.-smoothstep(.19,.5,abs(cell))));
	vec2 a = q*vec2(11.,12.) + index*12.;
	vec2 flow = vec2(clouds(a*.57+t*.093), clouds(a*.67-t*.074+4.))-.5;
	float body = clouds(a+flow*1.58+vec2(.17*t,.0));
	float fine = clouds(p*94.+flow*2.+vec2(t*.52,0.));
	float ridge = max(h-.098-floor_line,bulge);
	ridge += flow.y*.134 + (body-.5)*.124 + (fine-.5)*.047;
	// A pair of narrow eddies unravels along the advancing front.
	vec2 tendril = p - vec2(-.17-.04*index,.354-.076*index+.018*sin(t));
	tendril = curl(tendril,vec2(-.048,.012),.062,3.94+.82*cos(t*.71));
	float filament = (.011+.011*sin(15.*tendril.x)) - abs(tendril.y-.036*sin(19.*tendril.x+t*.67));
	filament += .034*(fine-.5);
	filament -= max(0.,abs(tendril.x-.056)-.15);
	ridge = max(ridge,filament);
	float cover = smoothstep(-.014,.022,ridge);
	float crest = exp(-abs(ridge-.009)*30.);
	float fold = smoothstep(.2,.8,body*.82+fine*.35-.09);
	float glow = clamp(.008-.44*p.x,0.,1.);
	vec3 shade = mix(vec3(.007,.006,.023),vec3(.039,.027,.087),fold);
	shade *= .96 - .11*index;
	shade += (.73*crest + .23*fold*fold)*mix(vec3(.092,.067,.16),vec3(.89,.28,.128),glow);
	shade += vec3(.36,.082,.04)*glow*glow;
	shade += light*(.19+fold*.86+crest*.45);
	return vec4(shade,cover);
}

// A narrow, broken filament inside the bank. Distance is measured to a warped segment.
float filament(vec2 p, vec2 a, vec2 b, float seed) {
	vec2 dir = b-a;
	float u = clamp(dot(p-a,dir)/dot(dir,dir),0.,1.);
	float offset = (clouds(vec2(u*7.,seed))-.5)*.29*length(dir);
	vec2 d = p-mix(a,b,u)-normalize(vec2(-dir.y,dir.x))*offset*sin(PI*u);
	float dist = length(d);
	return .96*exp(-dist*1010.)+.22*exp(-dist*176.)+.14*exp(-dist*54.);
}

void fragment() {
	if (pos.y < -.032) {
		discard;
	}
	vec2 p = pos;
	vec2 sun = p-vec2(-.373,.092);
	float heat = exp(-length(sun)*5.8);
	float dusk = smoothstep(.0,.55,p.y+.2*p.x);
	vec3 sky = mix(vec3(.76,.144,.077),vec3(.095,.042,.155),dusk);
	float streak = clouds(vec2(p.x*12.+seconds*.067,p.y*58.-p.x*12.+clouds(p*14.)*1.65));
	sky += vec3(.78,.31,.12)*smoothstep(.51,.75,streak)*(.97-dusk);
	sky += vec3(1.26,.48,.10)*heat*heat;
	sky += vec3(2.2,1.61,.66)*(1.-smoothstep(.027,.029,length(sun)));
	// A lower bank beyond the sunward escort leaves a gap for the disc.
	float scud = clouds(p*vec2(8.,18.)+vec2(seconds*.056,0.));
	float height = .022 + .119*smoothstep(.41,.67,-p.x) + (scud-.5)*.086;
	float veil = 1.-smoothstep(-.016,.017,p.y-height);
	sky = mix(sky,vec3(.15,.061,.16)+vec3(.39,.14,.13)*scud,veil*.75);
	vec2 source = vec2(.227,.232)+vec2(.029,.059)*sin(strike*5.);
	vec2 v = p-source;
	vec3 violet = vec3(.39,.21,1.);
	float bloom = exp(-length(v*vec2(9.,19.)));
	vec3 glow = violet*flash*bloom*.84;
	for (int i=0; i<3; i++) {
		vec4 layer = shelf(p,float(i),seconds*(.52+.21*float(i)),glow);
		sky = mix(sky,layer.rgb,layer.a);
		if (i==2 && flash>.001) {
			float seed = strike*37.+7.;
			vec2 fork = vec2(.057,.032+.022*sin(strike*3.7));
			float arc = filament(v,vec2(-.112,-.037+.056*sin(strike*2.4)),vec2(0.),seed);
			arc += filament(v,vec2(0.),fork,seed+2.);
			arc += filament(v,fork,vec2(.105,.115+.059*sin(strike*1.5)),seed+6.);
			arc += .55*filament(v,fork,vec2(.152,.027+.073*cos(strike*2.7)),seed+3.);
			arc += .39*filament(v,vec2(0.),vec2(-.052,.05+.024*cos(strike*2.)),seed+5.);
			sky += vec3(1.13,.78,2.3)*flash*flash*arc;
		}
	}
	sky += vec3(.55,.134,.024)*heat*heat;
	sky += vec3(.052,.027,.085)*exp(-abs(p.y)*25.);
	ALBEDO = sky;
	ALPHA = smoothstep(-.019,.028,p.y+.022*(streak-.5));
}
