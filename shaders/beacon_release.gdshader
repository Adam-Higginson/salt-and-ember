// The breaking crest catches in ragged patches as the beacon lights.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, fog_disabled, shadows_disabled;

uniform float brightness;
varying vec3 direction;

uniform sampler3D mist : filter_linear, repeat_enable;

void vertex() {
	direction = NORMAL;
	vec3 p = NORMAL * .74 + TIME * vec3(.04, -.027, .066);
	float roll = textureLod(mist, p, 0.).r;
	float air = textureLod(mist, p * 2.2 + roll * .22, 0.).r;
	VERTEX *= 1. + .27 * (roll - .5) + .13 * (air - .5);
}

void fragment() {
	vec3 p = direction * .74 + TIME * vec3(.04, -.027, .066);
	float roll = texture(mist, p).r;
	float air = texture(mist, p * 2.2 + roll * .22).r;
	float fleck = texture(mist, p * 6.8 - TIME * .16 + air * .3).r;
	float heat = smoothstep(.36, .76, roll * .38 + air * .34 + fleck * .28);
	float edge = 1. - clamp(dot(NORMAL, VIEW), 0., 1.);
	float rim = smoothstep(.12, .94, edge + (air - .5) * .6);
	vec3 hue = mix(vec3(1., .28, .045), vec3(1., .66, .24), heat * edge);
	ALBEDO = brightness * hue * (.008 + rim * .48 * heat * heat);
}
