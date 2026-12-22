shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/journal_leaf.gdshaderinc"

// The journal's cover and cloth, painted rather than polished: the book is held
// up in a view of its own, where PaintedLook's brush doesn't reach (#844).

uniform vec3 tint : source_color = vec3(0.4, 0.2, 0.1);
// Which way the brush went, and how small its dabs are.
uniform vec2 stroke = vec2(7.0, 26.0);
uniform float dabs : hint_range(0.0, 1.0) = 0.3;
// Metal only: a broad dab of light, not a glint.
uniform float gleam : hint_range(0.0, 1.0) = 0.0;

// The recipe tab only: sewn to the edge of a leaf this far up it, and bent with it.
uniform bool sewn = false;
uniform float sewn_at = 0.62;
uniform float side = 1.0;
uniform float turn = 0.0;
// How far it lies in front of its leaf, or behind it when other leaves cover it.
uniform float ahead = 0.0;

varying vec3 place;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(43.3, 91.7))) * 1672.5);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + 1.0), f.x), f.y);
}

void vertex() {
	place = VERTEX;
	if (sewn) {
		// The part past the edge carries straight on from the paper.
		float u = 1.0 + min(VERTEX.x, 0.0) / LEAF_WIDTH;
		float v = 0.5 - (sewn_at + VERTEX.y) / LEAF_HEIGHT;
		vec3 at = leaf_at(u, v, side, turn);
		vec3 along = normalize(at - leaf_at(u - 0.01, v, side, turn));
		vec3 up = normalize(leaf_at(u, v - 0.01, side, turn) - at);
		vec3 off = normalize(cross(along, up));
		VERTEX = at + along * max(VERTEX.x, 0.0) + off * (VERTEX.z + ahead);
		NORMAL = normalize(mat3(along, up, off) * NORMAL);
	}
}

void fragment() {
	vec2 p = place.xy + place.z * vec2(0.6, 0.8);
	p += 0.035 * vec2(noise(p * 6.0), noise(p * 6.0 + 9.0));
	float broad = noise(p * stroke * 0.45 + 3.0);
	float fine = noise(p * stroke * 1.7);
	// Dabs have an edge to them, so the noise is cut into soft steps.
	float dab = smoothstep(0.35, 0.65, broad) * 0.65 + smoothstep(0.3, 0.7, fine) * 0.35;
	// tools/art/journal_book.py keeps its tones at a fraction of BRIGHTEST.
	vec3 colour = tint * COLOR.rgb * 1.6;
	// Lighter dabs go warm and darker ones cool, as they would in gouache.
	colour *= mix(vec3(1.0) - dabs * vec3(0.55, 0.60, 0.50),
			vec3(1.0) + dabs * vec3(0.50, 0.38, 0.20), dab);
	ALBEDO = colour;
	ROUGHNESS = 1.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float lit = 0.45 * smoothstep(0.42, 0.56, facing) + 0.40 * smoothstep(0.68, 0.80, facing)
			+ 0.15 * smoothstep(0.90, 0.97, facing);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(vec3(0.10, 0.07, 0.10), vec3(0.34, 0.32, 0.28), lit);
	float shine = smoothstep(0.80, 0.93, dot(reflect(-LIGHT, NORMAL), VIEW));
	DIFFUSE_LIGHT += LIGHT_COLOR * gleam * shine * vec3(0.40, 0.33, 0.20);
}
