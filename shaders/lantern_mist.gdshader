shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float seconds;
uniform float flash;
uniform vec3 flame;
varying vec2 lamp;
varying vec2 stern;
uniform float offset;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xy;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.)).xyz;
	// Project the swinging flame onto this layer so the opening tracks it while aiming.
	lamp = mix(eye.xy,flame.xy,eye.z/(eye.z-flame.z));
	stern = mix(eye.xy,vec2(.272,.143),eye.z/(eye.z+1.24));
}

#include "res://shaders/spyglass_clouds.gdshaderinc"

void fragment() {
	if (pos.y < 0. || abs(pos.x) > 1.38) {
		discard;
	}
	vec2 p = pos;
	vec2 path = stern - lamp;
	vec2 rel = p - lamp;
	float u = clamp(dot(path,rel)/dot(path,path),0.,1.);
	float t = seconds + offset;
	float radius = .206 + .003*u + .057*sin(t*1.49+u*3.);
	float d = length(rel - u*path);
	vec2 tip = lamp - vec2(radius+.023, .038+.07*sin(t*.95));
	vec2 q = curl(p,tip,.155,3.3+sin(t*1.51));
	q = curl(q,stern+vec2(.18,.042),.163,-3.4-.7*sin(t*.84));
	q.x -= .097*t;
	float a = clouds(q*vec2(3.6,8.));
	float b = clouds(q*vec2(8.,18.)+a*2.+t*.2);
	float grain = clouds(p*vec2(16.,29.)+q*4.);
	float edge = d-radius+.127*(a-.5)+.06*(b-.5)+.05*(grain-.5);
	float depth = .137+.346*a+.21*(b-.5)-p.y;
	depth += .105*sin(6.*q.x+1.25*t);
	float wisps = smoothstep(-.06,.12,depth)*smoothstep(-.026,.059,edge);
	wisps *= smoothstep(-.181,-.011,p.y)*(1.-smoothstep(.78,1.36,abs(p.x)));
	// Thin at the lateral sides so a nearby veil never hides an escort.
	wisps *= .91*(1.-smoothstep(.37,.76,p.x));
	float gold = exp(-abs(edge)*29.-u*5.);
	vec3 shade = mix(vec3(.009,.006,.023),vec3(.081,.058,.136),smoothstep(.34,.79,a*.65+b*.45));
	shade *= .52+.87*grain;
	shade += vec3(.081,.063,.24)*flash*b;
	shade += vec3(.52,.177,.017)*gold;
	float front = exp(-abs(edge-.036)*13.)*(1.-smoothstep(.0,.22,u));
	wisps = max(wisps,front * smoothstep(.01,.17,p.y) * (1.-smoothstep(.15,.45,p.y)) * .84);
	// Scud splits at the bow, spiralling back over itself above and below the fire.
	vec2 lip = curl(rel, vec2(-radius-.042,.054), .137, 4.3+1.51*sin(t*1.43));
	float ribbon = lip.y - .035 - .103*sin(10.*lip.x+1.67*t) + (b-.5)*.146;
	float vapour = exp(-abs(ribbon)*22.) + .52*exp(-abs(ribbon+.076)*36.);
	vapour *= smoothstep(.10,.183,-rel.x)*(1.-smoothstep(.37,.55,-rel.x));
	wisps = max(wisps,.99*vapour);
	shade += vec3(.23,.068,.011)*vapour*exp(-abs(edge)*15.);
	// The vapour thins above the gunwales.
	wisps *= smoothstep(.0,.098,p.y)*(1.-smoothstep(.19,.339,p.y));
	wisps *= 1.-.79*smoothstep(-.34,-.05,p.x)*(1.-smoothstep(.28,.5,p.x));
	wisps *= .65+.49*grain;
	float halo = exp(-length(rel)*10.);
	ALBEDO = mix(shade,vec3(1.84,.68,.11),halo);
	ALPHA = min(.96,wisps*(1.08+.3*b))+.26*halo;
}
