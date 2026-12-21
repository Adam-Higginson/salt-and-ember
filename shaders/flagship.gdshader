shader_type spatial;
render_mode cull_disabled, fog_disabled, unshaded;

uniform vec3 pigment : source_color;
uniform bool brass;
uniform bool lamp;
uniform bool linen;
uniform bool pennant;
uniform float wind_offset;
global uniform float wind_strength;
global uniform float wind_gust;
varying vec3 local;
varying float ripple;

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
	local = VERTEX;
	float wind = min(wind_strength, 1.5) * (0.7 + 0.3 * wind_gust);
	if (pennant) {
		float u = UV.x;
		float phase = 12.0*u - (TIME+wind_offset)*3.6 + UV.y*0.45;
		ripple = cos(phase) * 0.8 + sin(phase * 2.0) * 0.18;
		VERTEX.x += 0.025 * u * sin(phase) * wind;
		VERTEX.y += 0.021 * u * sin(phase * 0.71) * wind;
	} else if (linen) {
		float slack = sin(UV.y * PI) * sin(PI*UV.x);
		ripple = sin(UV.x*27.0 + (TIME+wind_offset)*2.4 + VERTEX.y*7.0);
		VERTEX.z -= wind * 0.013 * slack * (ripple*0.3+1.0);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 sun = normalize(vec3(-0.76,0.45,0.29));
	float lit = dot(n,sun);
	float grain = noise(vec2(local.z*25.0 + local.x*19.0,local.y*910.0));
	float wash = noise(local.zy*96.0+local.xy*21.0);
	vec3 c = pigment * (0.66 + 0.21*grain + 0.22*wash);
	c *= mix(vec3(0.53,0.46,0.60),vec3(1.55,1.08,0.76), smoothstep(-0.6,0.78,lit));
	c += vec3(0.009,0.004,0.015);
	if (brass) {
		c *= 0.46 + 0.5*wash;
		c += vec3(1.,0.55,0.15) * pow(max(dot(n,normalize(sun+VIEW)),0.),12.) * 1.6;
	}
	if (linen || pennant) {
		float u = UV.x;
		float v = UV.y;
		float hem = min(min(u,1.-u),min(v,1.-v));
		float seams = abs(fract(u*8.0 + 0.5)-0.5);
		float fold = sin(u*50.27+v*1.2)+0.45*sin(u*101.0-v*4.0);
		float shade = 0.76 + 0.12*fold*pow(abs(2.*v-1.),2.) + 0.06*ripple;
		shade += 0.17*sin(u*PI) - 0.24*pow(1.-v,5.) + 0.07*wash;
		shade -= 0.18*(1.-smoothstep(0.0,0.045,seams)) + 0.19*(1.-smoothstep(0.,0.03,hem));
		c = mix(vec3(0.43,0.135,0.072),vec3(1.55,0.84,0.32),shade*shade);
		c *= 0.76 + 0.18*local.y + 0.07*grain;
		float backlit = smoothstep(.04,.91,u+.19*(wash-.5));
		c *= mix(vec3(.47,.36,.50), vec3(1.38,.94,.56),backlit);
		c *= .62+.38*smoothstep(.0,.23,v+.05*wash);
		c *= 1.-.25*smoothstep(.74,.86,wash);
		if (pennant) {
			vec2 arch = vec2((u-0.30)*3.25,max(0.,0.47-v));
			float d = abs(length(arch)-0.29);
			float aa = max(fwidth(d),0.002);
			float white = 1.0-smoothstep(0.067-aa,0.067+aa,d);
			c = mix(vec3(0.016,0.064,0.22),vec3(1.,0.88,0.68),white);
			c *= (0.86+0.25*ripple+0.09*wash)*(0.73+0.27*smoothstep(0.,.035,hem));
		}
	}
	if (lamp) {
		float pulse = 0.93+0.055*sin((TIME+wind_offset)*5.0)+0.025*sin((TIME+wind_offset)*13.0);
		float core = exp(-length(vec3(local.x,local.y+.126,local.z)*vec3(13.,48.,13.)));
		c = vec3(1.46,0.235,0.008)*pulse+vec3(4.,2.6,.48)*core;
	}
	float warmth = exp(-length(local-vec3(0.,.185,-.72))*11.);
	if (!linen && !pennant && !lamp) {
		c *= mix(vec3(.84,.7,.62),vec3(.24,.28,.45),smoothstep(-.44,.23,local.z));
		c += vec3(.012,.009,.024);
	}
	ALBEDO = c + vec3(1.3,.48,.06)*warmth;
}
