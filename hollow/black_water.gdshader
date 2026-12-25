// The water the Hollow's own place stands on: black, still, and deep. You walk
// on it. It shows what hangs below it, everything that stands on it upside down
// (the picture a camera under it takes), and rings where anything treads.
shader_type spatial;
render_mode cull_back, depth_draw_never, fog_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.012, 0.013, 0.024);
uniform vec3 mist : source_color = vec3(0.09, 0.08, 0.13);
uniform float mist_begin = 6.0;
uniform float mist_end = 27.0;
uniform float mist_curve = 1.5;
// How quickly the dark takes what is below, for each metre looked through.
uniform float murk = 0.02;
// What a camera mirrored in the water sees, in linear light.
uniform sampler2D mirror : filter_linear, repeat_disable;
// How much of it shows looking straight down, and along the water.
uniform float glass_down = 0.3;
uniform float glass_along = 0.92;
// Where feet have come down: x and z, how long ago, and how heavily.
uniform vec4 treads[12];
// Where a blow no pan can stop will land: its middle and which way it lies (x and z of each);
// how wide and long, or only how wide for a ring; and how far it has gathered.
uniform vec4 mark;
uniform vec2 mark_half;
uniform float gathered : hint_range(0.0, 1.0) = 0.0;
uniform vec3 mark_cold : source_color = vec3(0.42, 0.62, 0.8);

// Where blows have come down: x and z, how long ago, and how heavily.
uniform vec4 shocks[4];
uniform vec3 foam : source_color = vec3(0.6, 0.71, 0.82);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world.xz;
	vec2 slope = vec2(texture(field, at * 0.05 + TIME * 0.004).r,
			texture(field, at * 0.05 + 0.37 - TIME * 0.005).r) - 0.5;
	slope *= 0.05;
	float shine = 0.0;
	for (int i = 0; i < 12; i++) {
		float age = treads[i].z;
		if (age > 2.6 || treads[i].w <= 0.0) {
			continue;
		}
		vec2 out_from = at - treads[i].xy;
		float far = length(out_from);
		float ring = 0.12 + age * 1.15;
		float near = smoothstep(0.42, 0.0, abs(far - ring));
		float wave = sin((far - ring) * 26.0) * near * treads[i].w * (1.0 - age / 2.6);
		slope += out_from / (far + 0.01) * wave * 0.2;
		shine += max(wave, 0.0) * 0.32;
	}
	// One heavy swell going out from a blow, the hole it left, and the broken water in it.
	float lace = 0.0;
	float crests = 0.0;
	float trough = 0.0;
	for (int i = 0; i < 4; i++) {
		float age = shocks[i].z;
		float weight = shocks[i].w;
		if (age > 1.8 || weight <= 0.0) {
			continue;
		}
		vec2 out_from = at - shocks[i].xy;
		float far = length(out_from);
		vec2 away = out_from / (far + 0.01);
		float torn = texture(field, at * 0.13).r - 0.5;
		float gone = 1.0 - age / 1.8;
		float ring = 0.4 + 8.5 * age * (1.0 - 0.18 * age) + torn * 0.7;
		float wide = 0.3 + 0.4 * weight + age * 0.35;
		float off = (far - ring) / wide;
		float swell = exp(-off * off) * weight * gone;
		slope += away * off * swell * 1.5;
		// Its face is dark, and its crest thin and broken, with foam dragged in behind.
		float ragged = off + (texture(field, at * 0.9).r - 0.5) * 1.3;
		float crest_there = smoothstep(0.16, 0.0, abs(ragged - 0.25))
				+ 0.45 * smoothstep(0.07, 0.0, abs(ragged + 0.45));
		crests += crest_there * weight * weight * gone * (0.35 + 0.65 * smoothstep(-0.12, 0.1, torn));
		trough = max(trough, exp(-(off - 1.0) * (off - 1.0) * 2.0) * weight * gone);
		float hole = smoothstep(0.5 + 1.3 * weight, 0.0, far) * exp(-age * 7.0) * weight;
		slope -= away * hole * 1.4;
		float grain = abs(texture(field, at * 0.62 + away * age * 0.1).r - 0.5)
				+ 0.6 * abs(texture(field, at * 1.7 - away * age * 0.07).r - 0.5);
		float patch = smoothstep(0.7 + 1.6 * weight, 0.2, far - age * 0.8 + torn);
		lace += patch * smoothstep(0.075, 0.01, grain) * weight * gone * gone;
	}
	// The water itself trembles there, breaking up whatever it was showing.
	float trembling = 0.0;
	if (gathered > 0.0) {
		vec2 off = at - mark.xy;
		float torn = (texture(field, at * 0.21 + TIME * 0.03).r - 0.5) * 1.1;
		float inside = mark_half.x - length(off) + torn * 0.5;
		float ends = 1.0;
		if (mark_half.y > 0.0) {
			inside = mark_half.x - abs(dot(off, vec2(-mark.w, mark.z))) + torn * 0.35;
			ends = smoothstep(mark_half.y + 0.2, mark_half.y - 1.2, abs(dot(off, mark.zw)));
		}
		float there_now = smoothstep(0.0, 0.3, gathered) * (0.4 + 0.6 * gathered) * ends;
		vec2 chop = vec2(texture(field, at * 0.75 + TIME * 0.21).r,
				texture(field, at * 0.75 + 0.4 - TIME * 0.19).r) - 0.5;
		// Thin bright lips on the chop, and none of it filled in.
		float crest = smoothstep(0.035, 0.0, abs(chop.x + chop.y * 0.6));
		slope += chop * 0.9 * smoothstep(0.0, 0.4, inside) * there_now;
		float lip = smoothstep(-0.02, 0.1, inside) * smoothstep(0.55, 0.1, inside);
		trembling = (lip * (0.3 + 0.7 * crest) + smoothstep(0.0, 0.5, inside) * crest * 0.22) * there_now;
	}
	vec3 up = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec2 bent = SCREEN_UV + slope * 0.16;
	float raw = texture(depth_texture, bent).r;
	vec4 solid = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, raw, 1.0);
	float through = -solid.z / solid.w + VERTEX.z;
	if (through < 0.0) {
		bent = SCREEN_UV;
		raw = texture(depth_texture, bent).r;
		solid = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, raw, 1.0);
		through = max(-solid.z / solid.w + VERTEX.z, 0.0);
	}
	vec3 below = textureLod(screen_texture, bent, 0.0).rgb;
	vec3 seen = mix(deep, below, exp(-through * murk));
	float lean = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glance = pow(lean, 5.0);
	// The mirrored picture is upside down. It shivers along your line of sight.
	// Less of the screen the further off it is.
	float near_by = clamp(4.0 / length(VERTEX), 0.2, 1.0);
	vec2 there = vec2(SCREEN_UV.x + slope.x * 0.1 * near_by,
			1.0 - SCREEN_UV.y + slope.y * 0.3 * near_by);
	vec3 above = textureLod(mirror, clamp(there, vec2(0.001), vec2(0.999)), 0.0).rgb;
	// Dim things come back dimmer, so a body stands clear of its own reflection.
	above *= mix(0.55, 1.0, smoothstep(0.03, 0.25, max(above.r, max(above.g, above.b))));
	float misted = pow(smoothstep(mist_begin, mist_end, length(VERTEX)), mist_curve);
	ALBEDO = vec3(0.0);
	vec3 both = mix(seen, above, mix(glass_down, glass_along, pow(lean, 1.6)));
	both *= 1.0 - 0.6 * trough;
	EMISSION = mix(both + mist * (glance * 0.2 + shine), mist, misted * 0.85);
	EMISSION += mark_cold * (trembling * 0.13 + min(lace, 1.0) * 0.2);
	EMISSION += foam * min(crests, 1.0) * 0.36 * (1.0 - misted * 0.5);
	// The mirror already has the lamps in it.
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
