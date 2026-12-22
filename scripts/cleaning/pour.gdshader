shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;
uniform float dirt;
uniform bool drop;
// Milk or chocolate, which you can't see through. Clear alpha is water.
uniform vec4 thick : source_color = vec4(0.);

void fragment() {
	float a = UV.x * 6.283185;
	float t = UV.y;
	float run = t * 12. - TIME * 24. + sin(t*6.-TIME*8.+a);
	float streak = sin(6.*a + .63*sin(run + a*3.) + .4*cos(1.7*run));
	float ripple = sin(3.*a + run) * cos(a*5. + run*.65);
	float side = drop ? abs(NORMAL.x) : abs(cos(a));
	vec2 shift = vec2(.018 * (streak*.38 + cos(a)), .008*ripple);
	vec3 through = texture(backdrop, SCREEN_UV + shift).rgb;
	vec3 tint = mix(vec3(.045,.28,.32), vec3(.15,.072,.031), dirt);
	float body = drop ? .22 : (1.-pow(side, 4.)) * (.51 + .34*dirt);
	tint = mix(tint, thick.rgb*(.82+.3*(1.-side)), thick.a);
	body = mix(body, 1., thick.a);
	vec3 col = mix(through * vec3(.77,.87,.87), tint, body);
	float sky = smoothstep(.75,1.,side)*.25 + .13*smoothstep(.0,1.,streak);
	col += vec3(.53,.66,.69) * sky;
	col += vec3(1.0,.9,.71) * (smoothstep(.94,1.,streak)*(.19+.18*ripple)
			+ .54*smoothstep(.9,1.,ripple));
	float glint = sin(15.*a + sin(run*.4) + 2.*ripple);
	col += vec3(.25,.31,.33)*smoothstep(.93,1.,glint)*(.55+.42*streak);
	// Its shine is softer, and lies along it.
	vec3 cream = tint + (tint*.8 + .05) * smoothstep(.55,1.,streak*.5+.5*(1.-side));
	ALBEDO = mix(col, cream, thick.a);
	ALPHA = mix(drop ? .77 : .94, 1., thick.a);
}
