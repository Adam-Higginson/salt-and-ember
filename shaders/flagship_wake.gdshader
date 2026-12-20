shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform bool ocean;
uniform float flash;
uniform float wave_offset;
uniform vec2 lamp_position;
varying vec2 point;
varying vec2 eye;

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7))) * 4375.545);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}


void vertex() {
	// Keep the fine grid at the bow and spread its outer rings across the fleet.
	if (ocean) {
		vec2 outer = max(abs(VERTEX.xz) - vec2(.78), vec2(0.));
		VERTEX.xz += sign(VERTEX.xz) * outer * outer * outer * 32.;
	}
	point = VERTEX.xz;
	float z = point.y+.488;
	float curl = abs(point.x)-.205*sqrt(max(z,0.))-.085*z;
	float peak = exp(-abs(curl)*29.)*smoothstep(0.,.09,z)*(1.-smoothstep(.09,.84,z));
	VERTEX.y += peak*(.012+.034*noise(point*25.-vec2(0.,(TIME+wave_offset)*2.)));
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD,1.)).xz;
}

void fragment() {
	vec2 p = point;
	vec2 forward = normalize(eye - lamp_position);
	vec2 side = vec2(forward.y,-forward.x);
	vec2 r = vec2(dot(p-lamp_position,side),dot(p-lamp_position,forward));
	float t = TIME + wave_offset;
	float wave_bend = noise(r*vec2(13.,24.)+t*.3)*1.7;
	float chop = noise(r*vec2(17.,80.)+wave_bend+vec2(t*.6,-t*1.9));
	float wave = noise(r*vec2(6.,44.)+vec2(-t*.21,t*.98));
	float grain = noise(r*vec2(38.,210.)-t);
	float fleck = .5*chop+.32*wave+.18*grain;
	float edge = 1.-smoothstep(1.1,1.49,max(abs(p.x),abs(p.y)));
	if (ocean) {
		edge = 1. - smoothstep(2.,12.,length(p));
	}
	float reflection = exp(-abs(r.x+.086*(wave-.5))*10.-abs(r.y)*1.45);
	reflection *= smoothstep(-.27,.11,r.y);
	float sparkle = smoothstep(.56,.65,fleck+.19*reflection);
	float gold = reflection*(.54+sparkle*2.);
	float shadow = exp(-6.*abs(p.x)-4.*max(0.,abs(p.y)-.36));
	vec3 sea = mix(vec3(.009,.009,.048),vec3(.17,.097,.16),fleck);
	if (ocean) {
		vec2 bearing = normalize(p-eye);
		float x = dot(bearing,vec2(-.841,.541));
		float ripple = smoothstep(.39,.78,fleck);
		float path = exp(-abs(x+.09+(wave-.5)*.018)*84.);
		float violet = exp(-abs(x-.055+(wave-.5)*.04)*49.);
		sea *= mix(vec3(1.1,.75,.84),vec3(.34,.46,.87),smoothstep(-.1,.015,x));
		sea += vec3(1.54,.44,.065)*path*(.12+1.8*ripple);
		sea += vec3(.54,.19,1.34)*violet*flash*(.1+ripple);
	}
	sea *= 1.-shadow*.93;
	sea += vec3(.73,.24,.09)*pow(smoothstep(.44,.9,fleck),3.);
	sea += vec3(2.7,.91,.09)*gold + vec3(1.,.7,.34)*sparkle*gold*gold;
	// Paired crests break at the stem and disperse astern.
	float z = p.y+.488;
	float x = abs(p.x);
	float curl = x-.205*sqrt(max(z,0.))-.085*z;
	float foam = noise(p*34.-vec2(0.,t*3.));
	curl += (.5-foam)*.056+(.5-chop)*.038;
	float width = .025+.062*max(0.,z);
	float breaker = exp(-abs(curl)/width)+.51*exp(-abs(curl-.063)/(.45*width));
	breaker *= smoothstep(-.03,.045,z)*(1.-smoothstep(.2,1.68,z));
	breaker += .36*exp(-x*6.)*smoothstep(.76,.97,z);
	breaker *= 1.-smoothstep(1.4,2.8,z);
	float white = smoothstep(.72,1.17,breaker*.76+fleck*.57+foam*.32);
	sea = mix(sea,vec3(.38,.26,.34),clamp(breaker*.65,0.,1.));
	ALBEDO = mix(sea,mix(vec3(1.56,1.05,.57),vec3(.60,.41,.48),smoothstep(.05,.56,z)),white);
	ALPHA = edge*min(1.,(ocean ? .91 : .18)+gold+breaker+shadow);
}
