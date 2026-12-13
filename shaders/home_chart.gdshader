shader_type canvas_item;
render_mode unshaded;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D wash : filter_linear, repeat_disable;
uniform vec2 centre;
uniform vec2 span;
uniform float bloom = 1.0;

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	return mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
			mix(grain(i + vec2(0,1)), grain(i + 1.), f.x), f.y);
}

void fragment() {
	vec2 p = centre + (UV - .5) * span;
	vec2 cell = 1.0 / vec2(textureSize(wash, 0));
	float fleck = grain(floor(FRAGCOORD.xy)) - .5;
	float pigment = noise(p * 1.5) * .5 + noise(p * 4.) * .3 + noise(p * 12.) * .2;
	vec2 uv = (p + .5 + (pigment - .5) * .65) * cell;
	vec2 edge = min(UV, 1. - UV);
	float vignette = smoothstep(0., .12, min(edge.x, edge.y));
	vec3 paper = mix(vec3(.85,.67,.44), vec3(.995,.912,.745), .6 + .4 * vignette);
	paper += .043 * (noise(UV * 16.) + noise(UV * 64.) - 1.);
	vec3 field = texture(relief, uv).rgb;
	float h = field.r;
	float slope = texture(relief, uv - cell).r - texture(relief, uv + cell).r;
	vec3 sea = mix(vec3(.07,.43,.50), vec3(.29,.79,.77), smoothstep(.0,.08,h));
	sea += .09 * smoothstep(.68,.75,noise(p * vec2(1.5,9.)));
	vec3 land = mix(vec3(.69,.78,.37), vec3(.26,.53,.32), noise(p * .34));
	land = mix(land, vec3(.77,.63,.48), smoothstep(.04,.13,abs(slope)));
	land -= clamp(slope * 2., -.16, .18);
	land = mix(land, vec3(.99,.84,.54), smoothstep(.17,.58,field.g));
	land = mix(land, vec3(.18,.61,.64), smoothstep(.11,.5,field.b));
	vec3 coast = mix(sea, vec3(1.,.967,.80), smoothstep(.052,.08,h));
	vec3 paint = mix(coast, land, smoothstep(.08,.103,h)) + .24 * (pigment - .5);
	float wet = texture(wash, uv).r * (1.0 + (pigment - .5) + fleck * .25);
	float ink = smoothstep(.14, .5, wet - (1. - bloom) * .67);
	if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) {
		ink = 0.;
	}
	COLOR = vec4(mix(paper, paint, ink) + fleck * .045, 1.);
}
