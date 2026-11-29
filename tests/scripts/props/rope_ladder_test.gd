extends GameTestSuite
## Tests for RopeLadder (#231): the greybox ladder over the ship's side,
## built from the hull's measured outline. It hangs from just over the top
## edge, follows the planking down, trails into the sea, and has a path up
## its middle for the climbing cutscene.

const LADDER: String = "res://scenes/props/ship/rope_ladder.tscn"
const OUTLINE: String = "res://data/ship/hull_outline.tres"


func test_it_hangs_from_the_top_edge_into_the_water() -> void:
	var ladder: RopeLadder = _new_ladder(6.0, true)
	var outline: HullOutline = load(OUTLINE) as HullOutline
	var rungs: PackedVector3Array = ladder.rung_points()
	assert_int(ladder.rung_count()).is_greater(15)
	# The top rung is just under the edge, the last one under the water.
	assert_float(rungs[0].y).is_less(outline.rim_at(6.0))
	assert_float(rungs[0].y).is_greater(outline.rim_at(6.0) - 0.5)
	assert_float(rungs[rungs.size() - 1].y).is_less(0.0)
	# From the top down, every rung is lower than the last.
	for i: int in range(1, rungs.size()):
		assert_float(rungs[i].y).is_less(rungs[i - 1].y)


func test_it_follows_the_hulls_curve_just_off_the_planking() -> void:
	var ladder: RopeLadder = _new_ladder(6.0, true)
	var outline: HullOutline = load(OUTLINE) as HullOutline
	for rung: Vector3 in ladder.rung_points():
		assert_float(rung.z).is_equal(6.0)
		if rung.y < outline.low_y or rung.y > outline.rim_at(6.0):
			continue
		var hull: float = outline.half_width_at(6.0, rung.y)
		# Outside the hull, never inside it, and close by.
		assert_float(rung.x).is_greater(hull)
		assert_float(rung.x - hull).is_less(0.15)


func test_port_is_the_mirror_of_starboard() -> void:
	var starboard: RopeLadder = _new_ladder(4.0, true)
	var port: RopeLadder = _new_ladder(4.0, false)
	assert_int(port.rung_count()).is_equal(starboard.rung_count())
	for i: int in port.rung_count():
		var mirrored: Vector3 = starboard.rung_points()[i] * Vector3(-1.0, 1.0, 1.0)
		assert_vector(port.rung_points()[i]).is_equal_approx(mirrored, Vector3.ONE * 0.001)
	assert_vector(port.outward()).is_equal_approx(Vector3.LEFT, Vector3.ONE * 0.001)
	assert_vector(starboard.outward()).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)


func test_the_climb_goes_from_the_waterline_up_to_the_hook() -> void:
	var ladder: RopeLadder = _new_ladder(6.0, false)
	var bottom: Vector3 = ladder.climb_point(0.0)
	var top: Vector3 = ladder.climb_point(1.0)
	assert_float(bottom.y).is_between(0.0, 0.5)
	assert_vector(top).is_equal_approx(ladder.top_point(), Vector3.ONE * 0.001)
	# Up all the way, never down: the path follows the rungs.
	var last: float = -INF
	for step: int in 21:
		var point: Vector3 = ladder.climb_point(step / 20.0)
		assert_float(point.y).is_greater_equal(last)
		last = point.y
	# Asked past its ends, it stays on the ladder.
	assert_vector(ladder.climb_point(-1.0)).is_equal(bottom)
	assert_vector(ladder.climb_point(2.0)).is_equal(top)


func test_the_free_rungs_sway_but_the_top_stays_put() -> void:
	var ladder: RopeLadder = _new_ladder(6.0, true)
	var bottom: int = ladder.rung_count() - 1
	assert_vector(ladder.swayed_points()[0]).is_equal(ladder.rung_points()[0])
	assert_vector(ladder.swayed_points()[bottom]).is_equal(ladder.rung_points()[bottom])
	for frame: int in 50:
		await get_tree().process_frame
	var top: Vector3 = ladder.swayed_points()[0]
	var low: Vector3 = ladder.swayed_points()[bottom]
	assert_vector(top).is_equal(ladder.rung_points()[0])
	assert_vector(low).is_not_equal(ladder.rung_points()[bottom])
	# Out from the hull, never into it, and only a little.
	assert_float(low.x).is_greater_equal(ladder.rung_points()[bottom].x)
	assert_float(low.x - ladder.rung_points()[bottom].x).is_less_equal(ladder.sway * 1.5)


func test_it_draws_two_ropes_and_every_rung() -> void:
	var ladder: RopeLadder = _new_ladder(6.0, true)
	var ropes: MultiMesh = (ladder.get_child(0, true) as MultiMeshInstance3D).multimesh
	var rungs: MultiMesh = (ladder.get_child(1, true) as MultiMeshInstance3D).multimesh
	assert_int(rungs.instance_count).is_equal(ladder.rung_count())
	assert_int(ropes.instance_count).is_equal(2 * (ladder.rung_count() + 1))


# A ladder hung at [param at_z] on one side of the ship, in a tree.
func _new_ladder(at_z: float, starboard: bool) -> RopeLadder:
	var ladder: RopeLadder = (load(LADDER) as PackedScene).instantiate() as RopeLadder
	ladder.at_z = at_z
	ladder.starboard = starboard
	add_child(ladder)
	auto_free(ladder)
	return ladder
