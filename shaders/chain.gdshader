shader_type spatial;
// A chain between two points (#873). The mesh is a pile of links, each made at the
// origin lying along x with its number in UV2.x, counted from the far end: so the links
// go with the hook, and run out of the muzzle one after another.
render_mode cull_back;

#include "res://shaders/rope_line.gdshaderinc"

uniform float radius = 0.02;
uniform float metres = 1.0;
// How far apart the links sit.
uniform float pitch = 0.07;
uniform vec3 iron : source_color = vec3(0.30, 0.33, 0.39);
uniform vec3 worn : source_color = vec3(0.74, 0.62, 0.48);

varying float worn_share;

void vertex() {
	float t = 1.0 - (UV2.x + 0.5) * pitch / max(metres, 0.01);
	if (t < 0.0) {
		// Still on the drum.
		VERTEX = from_point;
	} else {
		vec3 way = normalize(line_at(min(t + 0.004, 1.0)) - line_at(max(t - 0.004, 0.0)));
		vec3 side = normalize(cross(way, abs(way.y) < 0.98 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		mat3 frame = mat3(way, cross(side, way), side);
		// The parts that rub are bright.
		worn_share = smoothstep(0.6, 1.0, abs(VERTEX.x) / (pitch * 0.72));
		VERTEX = line_at(t) + frame * VERTEX;
		NORMAL = frame * NORMAL;
	}
}

void fragment() {
	ALBEDO = mix(iron, worn, worn_share * 0.7);
	METALLIC = 0.55;
	ROUGHNESS = 0.42;
}
