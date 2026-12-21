shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, fog_disabled;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D wash : filter_linear, repeat_disable;
uniform sampler2D trail : filter_linear, repeat_disable;
uniform sampler2D old_wash : filter_linear, repeat_disable;
uniform float lift;
varying vec2 ground;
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

void vertex() {
	vec2 grid = vec2(textureSize(relief, 0));
	ground = VERTEX.xz + (grid - 1.0) * .5;
	float metres = textureLod(relief, (ground + .5) / grid, 0.0).r * 50. - 4.;
	VERTEX.y = max(0., metres) * lift;
}

void fragment() {
	vec2 p = ground;
	vec2 cell = 1.0 / vec2(textureSize(wash, 0));
	float fleck = grain(floor(FRAGCOORD.xy)) - .5;
	float pigment = noise(p * 1.5) * .5 + noise(p * 4.) * .3 + noise(p * 12.) * .2;
	vec2 uv = (p + .5 + (pigment - .5) * .65) * cell;
	vec3 field = texture(trail, uv).rgb;
	float h = texture(relief, uv).r;
	vec2 dx = vec2(cell.x, 0.);
	vec2 dz = vec2(0., cell.y);
	float sx = texture(relief,uv + dx).r - texture(relief,uv - dx).r;
	float sz = texture(relief,uv + dz).r - texture(relief,uv - dz).r;
	vec3 normal = normalize(vec3(-sx * 25. * lift, 1., -sz * 25. * lift));
	float sun = dot(normal, normalize(vec3(-.76, .85, -.52)));
	float slope = length(vec2(sx,sz));
	vec3 sea = mix(vec3(.07,.43,.50), vec3(.29,.79,.77), smoothstep(.0,.08,h));
	sea += .09 * smoothstep(.68,.75,noise(p * vec2(1.5,9.)));
	vec3 land = mix(vec3(.69,.78,.37), vec3(.26,.53,.32), noise(p * .34));
	land = mix(land, vec3(.77,.63,.48), smoothstep(.04,.13,abs(slope)));

	float cliffs = smoothstep(.055, .14, abs(slope));
	float contour = fract(h * 15.0 + pigment * .35);
	land -= vec3(.22,.17,.12) * cliffs * smoothstep(.77,.94,contour);
	// Built floors (MapGround) are grey setts in staggered rows, under their walls.
	vec2 tile = (p + (pigment - .5) * .3) * vec2(1.25, 1.7);
	tile.x += .5 * mod(floor(tile.y), 2.);
	vec2 inset = fract(tile);
	vec2 soft = fwidth(tile) * 1.5;
	vec2 face = smoothstep(vec2(0.), soft, inset) * smoothstep(vec2(0.), soft, 1. - inset);
	vec3 setts = mix(vec3(.70,.69,.66), vec3(.58,.58,.56), grain(floor(tile)));
	setts = mix(vec3(.47,.46,.44), setts, mix(.55, 1., face.x * face.y));
	land = mix(land, setts, smoothstep(.3,.7,texture(trail, uv).a));
	land = mix(land, vec3(.50,.40,.29), smoothstep(.23,.48,field.b));
	land += .19 * smoothstep(.52,.78,field.b) * noise(p * 3.);
	land = mix(land, vec3(.99,.84,.54), smoothstep(.15,.7,field.r));
	land = mix(land, vec3(.18,.61,.64), smoothstep(.11,.5,field.g));
	float shadow = 0.;
	for (int i=1; i<=5; i++) {
		float d = float(i) * 1.45;
		float ridge = texture(relief, uv - vec2(.82,.57) * d * cell).r;
		shadow = max(shadow, smoothstep(.3, 1.8, (ridge - h) * 50. * lift - d * .5));
	}
	land *= mix(vec3(.42,.51,.66), vec3(1.19,1.15,1.04), smoothstep(-.25, .99, sun));
	land *= mix(vec3(1.), vec3(.58,.68,.81), shadow);
	float foam = smoothstep(.035,.05,h) * (1. - smoothstep(.05,.058,h));
	sea += foam * smoothstep(.33,.65,pigment) * .35;
	vec3 coast = mix(sea, vec3(1.,.967,.80), smoothstep(.052,.08,h));
	vec3 paint = mix(coast, land, smoothstep(.08,.103,h)) + .24 * (pigment - .5);
	float fibre = 1.0 + (pigment - .5) + fleck * .25;
	vec2 edge = (vec2(noise(p * .31), noise(p * .42 + 3.)) - .5) * cell * 1.65;
	float fresh = texture(wash, uv + edge).r * fibre;
	float dry = texture(old_wash, uv + edge).r * fibre;
	float ink = smoothstep(.14, .5, max(dry, fresh - (1. - bloom) * 1.5));
	if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) {
		ink = 0.;
	}
	paint = clamp(paint + fleck * .045, vec3(0.), vec3(1.));
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint, vec3(2.2));
	float sea_edge = smoothstep(.05, .95, texture(relief, uv).g + (pigment - .5) * .32);
	float south = smoothstep(0., 7., (1. - uv.y) / cell.y + pigment - .5);
	ALPHA = ink * sea_edge * max(south, smoothstep(.04, .08, h));
}
