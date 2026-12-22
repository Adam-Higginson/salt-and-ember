// How a leaf of the held journal lies and turns. The paper and the cloth tab sewn
// to its edge both bend by this, so one never cuts through the other (#844).

const float LEAF_WIDTH = 1.58;
const float LEAF_HEIGHT = 2.12;

// u runs from the spine (0) to the edge (1), v down the page.
vec3 leaf_at(float u, float v, float side, float turn) {
	float rise = .095 * sin(u * PI) + .034 * smoothstep(.0, .17, u);
	float arc = turn * PI - sin(turn * PI) * (.53 * u + .12 * v);
	return vec3(side * LEAF_WIDTH * u * cos(arc),
		(.5 - v) * LEAF_HEIGHT + .018 * sin(u * 5.0 + side) + .042 * sin(turn * PI) * u,
		rise + sin(arc) * LEAF_WIDTH * u);
}
