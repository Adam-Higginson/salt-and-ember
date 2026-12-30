shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform bool split = false;
uniform bool pinnacle = false;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool wood = false;
uniform bool wrack = false;
uniform bool sand = false;
varying vec3 p;
varying vec3 up;
varying vec3 local;

float hash(vec3 q) {
	q = fract(q * vec3(.1031, .11369, .13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float noise3(vec3 a) {
	vec3 k = floor(a), f = fract(a);
	f = f*f*(3. - 2.*f);
	vec3 x=vec3(1.,0.,0.), y=x.yxz, z=x.zyx;
	return mix(mix(mix(hash(k),hash(k+x),f.x),mix(hash(k+y),hash(k+x+y),f.x),f.y),
		mix(mix(hash(k+z),hash(k+x+z),f.x),mix(hash(k+y+z),hash(k+x+y+z),f.x),f.y),f.z);
}

void vertex() {
	// UV.x runs from the anchored base to the loose end of each kelp blade.
	// The wrack stranded on the chalk stays still.
	if (wrack && UV.x > 0.0) {
		float surge = TIME * 1.72 + 0.69 * VERTEX.x + 0.42 * VERTEX.z;
		float ripple = TIME * 3.14 - 2.74 * VERTEX.x + 1.33 * VERTEX.z;
		VERTEX += UV.x * UV.x * vec3(0.15 * sin(surge),
				0.085 * cos(surge) + 0.033 * sin(ripple), 0.083 * cos(surge));
	}
	local = VERTEX;
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 q = p * vec3(2.5, 1.6, 2.4);
	q.x -= 1.28*p.y;
	float vein = noise3(q + noise3(p*1.5)) + .45*noise3(q*3.) + .2*noise3(q*12.);
	float shift = floor(vein*10.)*.1;
	float cut = abs(fract(q.x * .64 + .31 * q.z + .26*noise3(p*2.)) - .5);
	shift += .27*noise3(p*19.) - .09;
	shift -= .37 * (1. - smoothstep(.004,.035,cut));
	vec3 rock = mix(vec3(.15,.11,.115), vec3(1.,.82,.65), smoothstep(.33,1.27,shift));
	rock *= .73 + .42 * up.y + noise3(p*6.)*.25;
	rock *= mix(vec3(.58,.54,.58),vec3(1.),smoothstep(.07,1.,p.y+.6*noise3(p*3.)));
	float weed = smoothstep(.67,1.04,vein + up.y*.31 - p.y*.42);
	rock = mix(rock, vec3(.17,.125,.027), weed);
	float turf = smoothstep(.48,.78,up.y + vein*.43 - .28) * smoothstep(1.3,2.34,p.y);
	turf *= 1. - smoothstep(1.4,2.5,abs(local.z-3.86));
	float lichen = smoothstep(.46,.75,up.y*noise3(p*2.)+.22*vein);
	rock = mix(rock, vec3(.26,.2,.035)*vein, lichen*.72);
	rock = mix(rock, vec3(.35,.25,.05)*shift,turf * smoothstep(4.,6.,local.x));
	// Broken chalk beds run obliquely through the arch and the beach boulders.
	float stratum = p.x*.71 + p.z*.27 - p.y*.53 + .19*noise3(p*1.75) + .049*noise3(p*9.);
	float seam = abs(fract(stratum)-.5);
	float fleck = floor(noise3(p*vec3(22.,34.,18.))*6.)/6.;
	rock *= .71 + .58*fleck;
	// Cool chips below a pale broken ridge, flecked with ochre.
	float face = smoothstep(.18,.52,up.y-.63*up.x+.22*(fleck-.5));
	rock *= mix(vec3(.85,.85,.96), vec3(1.16,1.09,.99), face);
	float moss = smoothstep(.59,.85,vein*.69+fleck*.37-.12*abs(up.y-.5));
	rock = mix(rock,vec3(.34,.22,.047),.31*moss);
	rock *= .61 + .39*smoothstep(.004,.025+fwidth(stratum),seam);
	rock += vec3(.24,.21,.17)*smoothstep(.41,.68,up.y)*smoothstep(.27,.49,seam);
	rock *= mix(vec3(.45,.50,.69),vec3(1.),smoothstep(-.62,.47,up.y-up.x*.36));
	vec3 paint = sand ? COLOR.rgb * (.62 + .35 * shift + .14*noise3(p*25.)) * smoothstep(-.49,.67,p.y) : rock * COLOR.rgb;
	// A broken wet band on the exposed chalk, touched with ochre bladderwrack.
	if (!sand && !wood && !wrack && !pinnacle) {
		float wash = 1.-smoothstep(.11,.67,p.y-.43*(vein-.72));
		float shell = smoothstep(.64,.79,fleck+.22*vein);
		paint *= mix(vec3(1.),vec3(.49,.59,.64),wash);
		paint += vec3(.24,.21,.15)*shell*wash*smoothstep(.02,.22,p.y);
		float salt = noise3(q*6. + .43*shift);
		float pit = smoothstep(.57,.74,salt + .19*(vein-.8));
		float scale = smoothstep(.38,.58,up.y+.55*(salt-.55));
		float chips = smoothstep(.45,.79,vein-.41*abs(up.y-.24)+.25*fleck);
		paint *= mix(vec3(1.),vec3(.55,.48,.36),pit*chips*.88);
		paint += vec3(.265,.23,.18)*chips*scale*smoothstep(.48,.79,fleck);
		paint = mix(paint, vec3(.24,.14,.018)*(.34+1.2*salt), wash*chips*.51);
		paint += vec3(.51,.44,.32)*wash*smoothstep(.64,.83,salt)*smoothstep(.50,.68,fleck);
		// Thin, ragged turf over the top edges of the chalk shelves.
		float bank = smoothstep(.92, 1.96, p.y) * smoothstep(.36,.83,up.y);
		float tufts = smoothstep(.48,.73,salt*.43 + vein*.36 + .25*fleck);
		paint = mix(paint, vec3(.19,.18,.031) * (.36 + fleck + .43*shift), bank*tufts);
		paint += vec3(.13,.112,.092)*smoothstep(.32,.83,up.y)*fleck*(1.-bank*tufts);
		if (split) {
			float bedding = p.y - .37*p.x + .19*noise3(q*1.8) + .10*salt;
			float ledge = abs(fract(bedding*1.6)-.5);
			float joint = smoothstep(.004,.035+fwidth(bedding),ledge);
			float fissure = smoothstep(.43,.71,vein + .31*fleck);
			paint = paint * 1.16 + vec3(.27,.237,.21) * (.28 + shift) * COLOR.rgb;
			paint *= mix(1.,.42+.58*joint,fissure);
			paint *= .64 + .47*fleck + .36*salt;
		}
	}
	// Leave the detail of the imported pinnacles visible beneath the chalk wash.
	if (pinnacle) {
		vec3 art = texture(albedo_texture, UV).rgb;
		float value = dot(art, vec3(.28,.58,.14));
		float crack = smoothstep(.12,.47,value);
		vec3 milk = mix(art, vec3(value), .47) * vec3(1.26,1.21,1.17);
		float plane = smoothstep(-.04,.28,up.y - up.x*.91 + .14*(fleck-.5));
		paint = milk * mix(.59,1.11,crack) * (.84 + .28*fleck);
		paint *= mix(vec3(.67,.70,.84), vec3(1.03,1.,.94), plane);
		paint *= mix(vec3(.67,.64,.71), vec3(1.), smoothstep(.24,1.55,p.y));
	}
	// Planes of pale chalk broken by narrow slanting joints. Use the same
	// grain on both the hand-cut shelves and the imported pinnacles.
	if (!sand && !wood && !wrack) {
		vec3 bed = vec3(p.x-.58*p.y+.26*p.z, p.y+.38*p.z, p.z+.31*p.x);
		float facet = noise3(bed*vec3(4.9,2.9,4.3));
		float lip = bed.x*1.36 + .26*facet + .095*fleck;
		float joint = abs(fract(lip)-.5);
		float cut_width = max(.01,fwidth(lip));
		float gap = 1.-smoothstep(.006,.018+cut_width,joint);
		float chip = smoothstep(.5,.65,facet+.34*(fleck-.5));
		float dry = smoothstep(.17,.87,p.y) * smoothstep(-.5,.46,up.y);
		paint *= 1.-.67*gap*smoothstep(.27,.61,facet)*dry;
		paint += vec3(.136,.117,.105)*chip*dry*COLOR.rgb;
		paint *= 1.-.23*dry*(1.-smoothstep(.29,.46,facet+.22*(fleck-.5)));
	}
	float wet = .061 + sin(2.*TIME + p.x*2.3 + p.z)*.043 + .15 * (vein-.6);
	float foam = 1. - smoothstep(.024,.098,abs(p.y - wet));
	paint = mix(paint, vec3(.92,.86,.74), foam * smoothstep(.38,.98,vein) * (sand ? .07 : .08));
	// The sea draws the breaking wave. Only stain the wet sand beneath it.
	if (sand) {
		float damp = 1. - smoothstep(.105,.19,p.y+.022*vein);
		paint *= mix(vec3(1.),vec3(.69,.59,.52),damp);
	}
	if (sand && p.y < 0.) {
		vec3 bottom = mix(vec3(.012,.038,.041), vec3(.037,.132,.107), smoothstep(.33,.86,noise3(p*.72))) * (.46+.51*vein);
		paint = mix(paint, bottom, smoothstep(.0,.118,-p.y)*(1. - smoothstep(.82,2.56,-p.y)));
	}
	if (wood) {
		float curl = noise3(p * vec3(1.3, 7., 5.));
		float grain = sin(126.*p.y + 61.*p.z + 9.*curl);
		paint = COLOR.rgb * (.37 + .45*curl + .16*grain) * (.72 + .35*up.y);
	}
	if (wrack) {
		paint = COLOR.rgb * (.27 + 1.11*vein + .27*fleck) * smoothstep(-.27,.32,p.y);
	}
	ALBEDO = paint;
	ROUGHNESS = .96;
	EMISSION = paint * (sand ? vec3(.15,.112,.074) : vec3(.24,.196,.174));
	if (!sand && !wood && !wrack) EMISSION *= vec3(.76,.82,.97);
	if (sand && p.y < 0.) {
		EMISSION += paint * vec3(.046,.076,.078) * (1. - smoothstep(.34,.85,-p.y));
	}
}

void light() {
	float incidence = dot(NORMAL, LIGHT);
	float facing = max(0., incidence);
	if (LIGHT_IS_DIRECTIONAL) {
		float sun = smoothstep(.12, .52, incidence);
		if (sand) sun *= .79;
		vec3 warmth = mix(vec3(.68,.66,.87), vec3(1.53,1.29,1.), sun);
		// Pale planes facing the open sea catch warm light reflected from the shelf.
		if (!sand && !wood && !wrack) {
			// Soft skylight on the open planes, warmer at the edges of the ridges.
			float exposed = smoothstep(-.31,.86,up.y-.79*up.x+.29*up.z);
			float sky_fill = smoothstep(.16,.70, (INV_VIEW_MATRIX * vec4(LIGHT,0.)).y);
			DIFFUSE_LIGHT += LIGHT_COLOR * sky_fill * exposed * (.52 + .48*ATTENUATION)
					* vec3(.33,.306,.36) / PI;
			float ridge = smoothstep(.16,.86,up.y-.88*up.x+.07*up.z);
			float bounce = ((pinnacle || split) ? 1.88 : .66) * smoothstep(.5,1.85,p.y);
			// Preserve the grain when the sun strikes the seaward face directly.
			bounce *= 1. - .94*sun;
			warmth *= 1. - ((pinnacle || split) ? .57 : .13)*sun;
			DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * bounce * ridge * vec3(1.,.87,.69) / PI;
		}
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * warmth * (.62*facing + .48*sun + .095*smoothstep(.03,.87,up.y-up.x*.59)) / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * facing / PI;
	}
}
