shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/spyglass_clouds.gdshaderinc"

// How lit the banks are (1 as at dusk, lower at night) and how much of them
// the near fog hides (0 none, 1 all), set by the island's storm (#747).
uniform float light_level = 1.0;
uniform float veiled = 0.0;
// The banks part where the sun goes down: which way that is (x, z), how wide they part (lower is
// wider) and how clear it is there.
uniform vec2 sun_way = vec2(-0.37, -0.929);
uniform float parting = 0.79;
uniform float cleared = 0.76;

// The first voyage supplies the island centre in XZ and enables the local haze.
uniform vec3 chalk_shore = vec3(0.0);

varying vec3 point;

void vertex() {
	point = VERTEX;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// From out at sea the far side of the ring is past the camera's far plane,
	// which cut the banks off in a straight line. Hold them just inside it
	// (depth is reversed: 0 is far).
	POSITION.z = max(POSITION.z, 0.000001 * POSITION.w);
}

void fragment() {
	// Sample the circumference in XZ, keeping the banks continuous across north.
	vec2 dir = normalize(point.xz);
	float h = point.y / length(point.xz);
	if (h > .255 || h < -.034) {
		discard;
	}
	float t = TIME * .074;
	float sun = smoothstep(parting, .998, dot(dir, sun_way));
	float ridge = noise(dir*3.6 + .12*sin(t))*.64 + noise(dir*8.2)*.36;
	float mass = smoothstep(.21, .76, ridge) * (1.-.83*sun);
	float height = .047 + .142*mass;
	vec2 q = dir*(14. + h*19.) + vec2(t*.42,0.);
	float lobe = sin(25.*dir.x + 19.*dir.y + sin(t*.7));
	q += vec2(.45*lobe, .38*cos(31.*dir.y - 14.*dir.x + t*.21))*smoothstep(.01,.12,h);
	float flow = clouds(q*.52 + t*.18);
	float body = clouds(q + vec2(flow*1.61,-t*.23));
	float fine = clouds(q*4.9 + body + vec2(t,-t*.66));
	float depth = height - h + (flow-.5)*.074 + (body-.5)*.107 + (fine-.5)*.038;
	float cover = smoothstep(-.022,.018,depth);
	float light = smoothstep(.25,.83,.67*body+.38*fine);
	float rim = exp(-abs(depth)*37.);
	vec3 shade = mix(vec3(.013,.009,.046),vec3(.106,.074,.163),light);
	shade += mix(vec3(.27,.13,.15),vec3(1.,.31,.09),sun)*rim*(.30+light);
	shade = mix(shade, vec3(.5,.22,.25), .26*(1.-smoothstep(.0,.064,h)));
	// Sunlight caught by salt haze over the open water beyond Gull's Rest.
	float air = chalk_shore.z * (1.0 - smoothstep(32., 67., distance(CAMERA_POSITION_WORLD.xz, chalk_shore.xy)))
			* smoothstep(.27, .86, -dir.y) * smoothstep(.52, 1., light_level);
	float bloom = smoothstep(.34,1.09, .57*flow + .29*body + .14*fine + .87*h - .25*dir.x);
	vec3 pearl = mix(vec3(.24,.18,.44), vec3(.97,.628,.68), bloom);
	pearl = mix(vec3(.194,.149,.346), pearl, smoothstep(-.02,.092,h + .056*(fine-.5)));
	shade = mix(shade, pearl * (.76 + .44*light) + rim*vec3(.23,.16,.11), air*.93);
	cover = mix(cover, 1., air * .68 * (1. - smoothstep(.078,.18,h + .086*(fine-.5))));
	// A local bloom travels between the tallest banks. Only the light fades.
	float cycle = floor(TIME/11.);
	float age = mod(TIME,11.) - 2.7;
	float pulse = smoothstep(0.,.14,age)*exp(-3.4*max(0.,age-.14));
	float angle = -1.26 + 2.4*cycle;
	vec2 bolt = vec2(cos(angle), sin(angle));
	float spread = length(vec2(length(dir-bolt)*6., (h-.072)*19.));
	shade += vec3(1.3,.87,2.4)*pulse*exp(-spread)*(light+.28);
	ALBEDO = shade * light_level;
	ALPHA = cover*(.64+.35*mass)*(1.-cleared*sun)*smoothstep(-.031,.006,h)
			*(1.-smoothstep(.21,.253,h))*(1.-veiled);
}
