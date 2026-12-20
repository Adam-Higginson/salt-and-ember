shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D wash_map : filter_linear, repeat_disable;
uniform sampler2D damp_map : filter_linear, repeat_disable;
uniform float drying = 1.;
uniform vec3 contact = vec3(-1.,-1.,0.);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float scatter(vec2 uv) {
	vec3 a = fract(uv.xyx*vec3(.1099,.1131,.1371));
	a += dot(a, a.yzx + 19.71);
	return fract((a.x+a.y)*a.z);
}

void fragment() {
	float fleck = scatter(floor(UV*vec2(790.,550.)));
	float fibre = sin(world.x*515. + 1.4*sin(world.z*19. + world.x*21.));
	vec2 at = UV + vec2(fleck-.5, fibre*.24)*.002;
	vec4 state = texture(wash_map,at);
	float grain = .76 + .38*fleck + .09*fibre;
	float soil = smoothstep(.025,.61,state.r);
	float damp = texture(damp_map,at).r * drying;
	float wet = max(state.g,damp*.38);
	float foam = state.b;
	float edge = smoothstep(0.,.044,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
	float shadow = (1.-smoothstep(.035,.075,length((UV-contact.xy)*vec2(1.43,1.))))*contact.z;
	vec3 clay = mix(vec3(.19,.071,.024),vec3(.059,.019,.006),state.g)*grain;
	float glint = .5+.5*sin(9.*world.x+7.*world.z+.17*fibre);
	glint = pow(glint,5.)*(.56+.44*fleck);
	vec3 film = vec3(.021,.012,.008)+glint*vec3(.35,.27,.16);
	vec3 slurry = mix(vec3(.098,.052,.022),vec3(.25,.17,.095),glint)*(.92+.08*fleck);
	vec3 col = mix(film,slurry,foam*.68);
	vec2 cell = at*vec2(62.,43.);
	float seed = scatter(floor(cell));
	vec2 offset = vec2(seed,scatter(floor(cell)+4.))-.5;
	float bubble = length(fract(cell)+.36*offset-.5);
	float ring = 1.-smoothstep(.015,.067,abs(bubble-.08-.22*seed));
	col += foam*.32*ring*seed*seed;
	col += vec3(.34,.38,.4)*pow(glint,3.)*wet;
	col = mix(col,clay,soil);
	float rim = max(0.,state.r - texture(wash_map,at-vec2(.002,.003)).r);
	col += rim*vec3(.29,.147,.062)*(1.-state.g);
	float coverage = max(soil*.98,edge*max(wet*(.42+.26*glint),foam*.58));
	ALBEDO = mix(col,vec3(.01,.004,.002),shadow);
	ALPHA = max(coverage,shadow);
}
