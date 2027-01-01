shader_type spatial;

// Object-space paint coordinates keep the grain fixed as a bucket or lever turns.
// The batch uses a unit cube, with its real dimensions on each instance transform.
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec3 stain : source_color;
uniform int finish;
uniform bool square_cut;
uniform bool metre_uv;
// Light of its own, for what must keep its colour in shadow.
uniform float ember = 0.0;

const int TIMBER = 0;
const int DECK = 1;
const int MASONRY = 2;
const int IRON = 3;
const int BRASS = 4;
const int LAMP = 5;

varying vec2 face;
varying vec2 extent;
varying vec3 face_u;
varying vec3 face_v;
varying float seed;
varying float upward;

float pick(vec2 id) {
	vec3 a = fract(id.xyx * vec3(0.1031, 0.1137, 0.1379));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	vec3 size_m = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
	vec3 p = VERTEX * size_m;
	vec3 n = abs(NORMAL);
	// Wall faces use horizontal U, vertical V. Top faces run in the XZ plane.
	vec3 u = n.x > 0.5 ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
	vec3 v = n.y > 0.5 ? vec3(0.0,0.0,1.0) : vec3(0.0,1.0,0.0);
	if (square_cut && finish <= DECK && abs(dot(p,u)) < abs(dot(p,v))) {
		// Large floor panels span the whole gangway. The boards run across it.
		if (!(finish == DECK && n.y > 0.5 && abs(p.x) > 1.45)) {
			vec3 across = u;
			u = v;
			v = across;
		}
	}
	face = vec2(dot(p, u), dot(p, v));
	extent = abs(face);
	face_u = normalize((MODELVIEW_MATRIX * vec4(u,0.0)).xyz);
	face_v = normalize((MODELVIEW_MATRIX * vec4(v,0.0)).xyz);
	upward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	seed = pick(vec2(float(INSTANCE_ID), dot(size_m, vec3(1.1, 3.5, 7.0))));
	if (!square_cut) {
		face = metre_uv ? UV : p.xy + vec2(0.67, -0.79) * p.z;
	}
}

float dab(vec2 p) {
	return texture(brush, p).r;
}

void fragment() {
	// Posts, bars and rings thin away as the camera comes right up against them.
	if (!IN_SHADOW_PASS && (finish == 0 || finish == 3 || finish == 4)) {
		float near = smoothstep(0.7, 1.7, length(VERTEX));
		float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (near < grain) {
			discard;
		}
	}
	vec2 at = face + vec2(seed * 5.3, seed * 9.2);
	vec2 margin = square_cut ? extent - abs(face) : vec2(1.0);
	vec2 inside = sign(face);
	float wash = dab(at * vec2(0.12, 0.18));
	float stroke = dab(at * vec2(0.48, 0.63) + wash * 0.022);
	float fleck = dab(at * vec2(1.62, 2.19));
	float width = 0.012;
	float wet = smoothstep(0.46, 0.64, wash * 0.58 + stroke * 0.42);
	float polish = 0.0;
	vec3 paint = stain;
	float rough = 0.74;
	vec3 shine = vec3(0.0);
	float facing = max(0.0, dot(NORMAL, VIEW));
	float grazing = pow(1.0 - clamp(facing, 0.0, 1.0), 3.0);

	if (finish <= DECK) {
		// Local long cuts through the grain, with separate plank seams on broad floors.
		float board = seed;
		if (finish == DECK && square_cut && extent.y > 0.53 && upward > 0.9) {
			float count = max(1.0, round(extent.y * 2.0 / 0.37));
			float index = (face.y / extent.y + 1.0) * 0.5 * count;
			board = pick(vec2(floor(index), seed));
			float along = fract(index) - 0.5;
			margin.y = (0.5 - abs(along)) * extent.y * 2.0 / count;
			inside.y = sign(along);
		}
		vec2 cut = at + vec2(board, board * 3.0);
		// Long, nearly straight grain: a timber was one tree.
		cut.x *= finish == TIMBER ? 0.45 : 1.0;
		cut.y += (wash * 0.055 + stroke * 0.005) * (finish == DECK ? 0.24 : 0.38);
		float grain = dab(cut * vec2(0.062, 0.69));
		float fibre = dab(cut * vec2(0.17, 2.9));
		if (finish == DECK) {
			grain = mix(0.5, grain, 0.55);
			fibre = mix(0.5, fibre, 0.63);
			paint *= vec3(0.81, 0.72, 0.78);
		}
		float patch = smoothstep(0.42, 0.55, grain + (wash - 0.5) * 0.44);
		paint *= mix(0.7, 1.27, board) * mix(finish == TIMBER ? 0.92 : 0.81, finish == TIMBER ? 1.05 : 1.12, patch);
		paint *= 1.0 + (grain - 0.5) * 0.62 + (fibre - 0.5) * 0.54 + (wash - 0.5) * 0.5;
		if (finish == TIMBER) {
			// Old wood close to: fine grain, a few long splits, and most of the red gone out of it.
			float hair = dab(cut * vec2(0.24, 6.7));
			float check = dab(cut * vec2(0.09, 1.35) + 0.31);
			paint *= 1.0 + (hair - 0.5) * 0.6;
			paint = mix(paint, vec3(dot(paint, vec3(0.34, 0.5, 0.16))) * vec3(1.12, 0.98, 0.84), 0.42);
			paint *= 1.0 - 0.62 * smoothstep(0.035, 0.0, abs(check - 0.44)) * smoothstep(0.4, 0.6, wash);
		}
		// Bleached splinters break through a cooler, water-darkened stain.
		float patina = (1.0 - patch) * (0.23 + 0.2 * wet) * (finish == TIMBER ? 0.4 : 1.0);
		paint = mix(paint, vec3(0.046, 0.066, 0.092), patina);
		paint += vec3(0.1, 0.068, 0.042) * smoothstep(0.65, 0.8, fibre) * patch;
		float varnish = smoothstep(0.47, 0.66, wash * 0.74 + grain * 0.26) * max(upward, 0.0);
		float sparkle = smoothstep(0.66, 0.78, stroke + (fleck - 0.5) * 0.32);
		rough = mix(0.59, 0.32, varnish);
		shine += vec3(0.032, 0.054, 0.075) * grazing * varnish;
		shine += vec3(0.2, 0.12, 0.065) * varnish * sparkle * (0.18 + grazing);
	} else if (finish == MASONRY) {
		width = 0.036;
		// Small cut stones already have faces and joints. Lay courses on large panels.
		float course = seed;
		if (square_cut && max(extent.x, extent.y) > 0.96) {
			vec2 block_m = abs(upward) > 0.8 ? vec2(1.5, 1.03) : vec2(1.05, 0.57);
			vec2 count = max(vec2(1.0), round(extent * 2.0 / block_m));
			vec2 grid = (face / extent + 1.0) * 0.5 * count;
			if (abs(upward) > 0.8 && count.x > 2.0) {
				// Long flags and short ones, row by row.
				float row = pick(vec2(floor(grid.y), seed * 7.0));
				count.x = max(2.0, round(count.x * mix(0.62, 1.5, row)));
				grid.x = (face.x / extent.x + 1.0) * 0.5 * count.x;
			}
			grid += (vec2(stroke, fleck) - 0.5) * 0.048;
			if (count.x > 1.0) {
				grid.x += mod(floor(grid.y), 2.0) * 0.5;
			}
			course = pick(floor(grid) + seed * 9.0);
			vec2 local = fract(grid) - 0.5;
			vec2 joints = (0.5 - abs(local)) * extent * 2.0 / count;
			inside = mix(inside, sign(local), step(joints, margin));
			margin = min(margin, joints);
		}
		// Flat, angled marks run along the bedding of the rock.
		vec2 strata = vec2(at.x, at.y + at.x * 0.38) * vec2(0.076, 0.32);
		float slate = dab(strata + (wash - 0.5) * 0.018);
		float flake = smoothstep(0.43, 0.54, slate + (stroke - 0.5) * 0.23);
		if (upward > 0.88) {
			// Underfoot the marks are worn nearly smooth.
			flake = mix(0.5, flake, 0.3);
		}
		paint *= mix(0.71, 1.21, course) * mix(0.79, 1.17, flake);
		paint *= 1.0 + (fleck - 0.5) * 0.18 + (stroke - 0.5) * 0.31 + (wash - 0.5) * 0.48;
		float salt = dab(at * vec2(1.3, 0.21));
		paint += vec3(0.03, 0.032, 0.034) * smoothstep(0.64, 0.92, salt + (fleck - 0.5) * 0.25)
				// It runs down walls. On a floor it looks like rain.
				* (1.0 - step(0.88, upward));
		rough = 0.79 - smoothstep(0.43, 0.64, wash * 0.61 + slate * 0.39) * 0.36;
		if (abs(upward) < 0.5 && square_cut) {
			// A stone gone here and there, and the damp come down from every ledge.
			paint *= course < 0.07 ? 0.42 : 1.0;
			float weeps = smoothstep(0.55, 0.68, dab(vec2(at.x * 0.31, at.y * 0.035)));
			paint *= 1.0 - 0.4 * weeps;
		}
		if (upward > 0.88) {
			// Cracked right across, now and then.
			float crack = abs(dab(at * vec2(0.11, 0.13) + 0.37) - 0.5);
			paint *= 1.0 - 0.6 * smoothstep(0.012, 0.003, crack) * step(0.55, course);
			// A few broad wet stretches with dry stone between them.
			float broad = dab(at * vec2(0.021, 0.027));
			float pool = smoothstep(0.44, 0.56, broad * 0.8 + wash * 0.14 + slate * 0.06);
			paint *= mix(vec3(0.83), vec3(0.48, 0.51, 0.59), pool);
			rough = mix(0.58, 0.4, pool);
			shine += vec3(0.016, 0.033, 0.056) * pool * grazing;
		}
	} else if (finish == IRON || finish == BRASS) {
		bool brass = finish == BRASS;
		polish = brass ? 0.47 : 0.08;
		rough = (brass ? 0.35 : 0.49) - wet * 0.15;
		paint *= 1.0 + (stroke - 0.5) * 1.28 + (fleck - 0.5) * 0.94;
		if (!brass) {
			float rust = smoothstep(0.62, 0.76, stroke + (wash - 0.5) * 0.51);
			paint = mix(paint, vec3(0.23, 0.068, 0.021), rust * 0.75);
		}
		// Broken bands of warm light and cool sky in the hammered metal.
		vec3 reflection = reflect(-VIEW, NORMAL);
		float band = reflection.y + (fleck - 0.5) * 0.16;
		float glint = smoothstep(0.72, 0.92, band) + 0.8 * smoothstep(0.92, 0.99, -band);
		shine += (brass ? vec3(0.55, 0.23, 0.046) : vec3(0.095, 0.08, 0.072))
				* (0.13 + glint + grazing * 0.92);
		float flash = dot(reflection, vec3(-0.47, 0.66, 0.58)) + (stroke - 0.5) * 0.09;
		shine += vec3(1.0, 0.64, 0.24) * (brass ? 1.46 : 0.37) * smoothstep(0.92, 0.99, flash);
		if (brass && stain.r < 0.4) {
			// Old green bronze: chalky, with the brown metal showing where hands have been.
			shine *= 0.1;
			polish = 0.12;
			rough = 0.74;
			paint = mix(paint, vec3(0.42, 0.66, 0.55), 0.5 * smoothstep(0.52, 0.64, fleck));
			paint = mix(paint, vec3(0.16, 0.1, 0.06), 0.75 * smoothstep(0.58, 0.68, stroke));
		}
	} else if (finish == LAMP) {
		float core = square_cut ? 1.0 - smoothstep(0.19, 1.0, length(face / extent)) : facing;
		paint = vec3(0.12, 0.045, 0.006);
		shine = stain * vec3(2.8, 1.28, 0.51) + vec3(2.1, 1.56, 0.51) * core;
		rough = 0.24;
	} else {
		paint *= 1.0 + (wash - 0.5) + (fleck - 0.5) * 0.55;
	}

	if (square_cut && finish != LAMP) {
		// Cut a soft narrow bevel into the light, keeping silhouettes and collisions.
		vec2 aa = max(fwidth(face) * 0.6, vec2(0.0001));
		width *= 0.67 + 0.83 * stroke + 0.48 * (fleck - 0.5);
		vec2 rim = 1.0 - smoothstep(vec2(0.0), vec2(width) + aa, margin);
		rim *= min(vec2(1.0), vec2(width) / aa);
		vec3 bevel = face_u * (inside.x * rim.x) + face_v * (inside.y * rim.y);
		NORMAL = normalize(NORMAL + bevel * 0.82);
		float lip = max(rim.x, rim.y);
		float chip = smoothstep(0.41, 0.68, fleck + (stroke - 0.5) * 0.65);
		vec3 wear = finish == BRASS ? vec3(0.94, 0.63, 0.21) : vec3(0.33, 0.27, 0.23);
		if (finish <= DECK) {
			wear = vec3(0.29, 0.23, 0.19);
		}
		if (finish == MASONRY && abs(upward) < 0.5) {
			wear *= 0.45;
		}
		if (finish == MASONRY && upward > 0.88) {
			// Dirt lies in the joints of a floor: they are darker than the stone.
			wear = vec3(0.045, 0.042, 0.05);
			paint *= 1.0 - 0.55 * lip;
		}
		paint = mix(paint, wear, chip * lip * 0.71);
		paint *= 1.0 - 0.63 * smoothstep(0.66, 1.0, lip);
		if (finish <= DECK) {
			// A dark joint and a broken line of sun on the higher edge of the plank.
			vec2 recess = (1.0 - smoothstep(vec2(0.002), 0.011 + aa, margin))
					* min(vec2(1.0), 0.019 / aa);
			float seam = max(recess.x, recess.y);
			if (finish == DECK) {
				paint *= 1.0 - 0.72 * seam;
			}
			vec2 trim = 1.0 - smoothstep(vec2(0.0), 0.009 + aa, abs(margin - 0.014));
			trim *= min(vec2(1.0), 0.015 / aa) * (0.68 + 0.32 * inside);
			shine += vec3(0.17, 0.082, 0.03) * max(trim.x, trim.y) * chip * (1.0 - seam);
		}
	}
	ALBEDO = max(paint, vec3(0.0));
	ROUGHNESS = rough;
	METALLIC = polish;
	EMISSION = shine + stain * ember;
}
