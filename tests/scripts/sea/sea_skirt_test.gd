extends GameTestSuite
## Tests for SeaSkirt (#318): the ring of coarse water round the sea's plane
## that carries the sea out to the horizon, joined to the plane's edge point
## for point, its waves fading out.

const HOME: String = "res://scenes/prototype/intro/home_waters.tscn"
## A small plane to build round: 40 m square, 9 divisions each way.
const SIZE: Vector2 = Vector2(40.0, 40.0)
const DIVISIONS: Vector2i = Vector2i(9, 9)
## The home island's summit stands this far from the middle of the sea (its
## mooring at about (0, 40, 70)).
const SUMMIT_OFFSET: float = 70.0
## The home waters cameras' far plane.
const CAMERA_FAR: float = 1200.0


func test_its_inner_edge_is_the_planes_edge_point_for_point() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = SIZE
	plane.subdivide_width = DIVISIONS.x
	plane.subdivide_depth = DIVISIONS.y
	var edge: Dictionary[Vector3i, bool] = {}
	var plane_points: PackedVector3Array = plane.get_mesh_arrays()[Mesh.ARRAY_VERTEX]
	for point: Vector3 in plane_points:
		if is_equal_approx(absf(point.x), SIZE.x / 2.0) or is_equal_approx(absf(point.z), SIZE.y / 2.0):
			edge[_key(point)] = true

	var skirt: SeaSkirt = _skirt()
	var ring: PackedVector3Array = _ring(skirt, 0)

	assert_int(ring.size()).is_equal(edge.size())
	for point: Vector3 in ring:
		assert_bool(edge.has(_key(point))).override_failure_message(
				"%s isn't on the plane's edge" % point).is_true()


func test_it_reaches_out_by_its_reach_closest_together_at_the_edge() -> void:
	var skirt: SeaSkirt = _skirt()
	var distances: PackedFloat32Array = skirt.ring_distances()

	assert_int(distances.size()).is_equal(skirt.rings + 1)
	assert_float(distances[0]).is_equal(0.0)
	assert_float(distances[distances.size() - 1]).is_equal_approx(skirt.reach, 0.01)
	assert_float(distances[1]).is_equal_approx(skirt.first_step, 0.01)
	for i: int in range(1, distances.size() - 1):
		assert_float(distances[i + 1] - distances[i]).is_greater(distances[i] - distances[i - 1])
	var outer: PackedVector3Array = _ring(skirt, skirt.rings)
	for point: Vector3 in outer:
		assert_float(maxf(absf(point.x), absf(point.z))).is_equal_approx(
				SIZE.x / 2.0 + skirt.reach, 0.01)


func test_its_waves_fade_out_from_full_at_the_edge() -> void:
	var skirt: SeaSkirt = _skirt()
	var colours: PackedColorArray = skirt.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var around: int = _ring(skirt, 0).size()

	assert_float(colours[0].a).is_equal(1.0)
	assert_float(colours[colours.size() - 1].a).is_equal(0.0)
	var last: float = 1.0
	for ring: int in skirt.rings + 1:
		var share: float = colours[ring * around].a
		assert_float(share).is_less_equal(last)
		last = share


func test_every_triangle_faces_up() -> void:
	# Clockwise seen from above is the front Godot draws, so each triangle's
	# (b - a) x (c - a) points down.
	var skirt: SeaSkirt = _skirt()
	var arrays: Array = skirt.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var turn: Vector3 = (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
		assert_float(turn.y).is_less(0.0)


func test_home_waters_sea_reaches_past_the_horizon_from_the_summit() -> void:
	var runner: GdUnitSceneRunner = scene_runner(HOME)
	var world: Node3D = runner.scene() as Node3D
	var sea: Sea = world.get_node(^"SeaSurface") as Sea
	var skirt: SeaSkirt = world.get_node(^"SeaSurface/Skirt") as SeaSkirt
	var plane: PlaneMesh = sea.mesh as PlaneMesh

	assert_object(skirt.mesh).is_not_null()
	assert_object(skirt.material_override).is_same(sea.material_override)
	# Every way from the summit the water goes on until the camera stops
	# drawing: its nearest outer edge is past the far plane.
	var nearest_edge: float = plane.size.x / 2.0 + skirt.reach - SUMMIT_OFFSET
	assert_float(nearest_edge).is_greater(CAMERA_FAR)


func _skirt() -> SeaSkirt:
	var sea: MeshInstance3D = MeshInstance3D.new()
	auto_free(sea)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = SIZE
	plane.subdivide_width = DIVISIONS.x
	plane.subdivide_depth = DIVISIONS.y
	sea.mesh = plane
	var skirt: SeaSkirt = SeaSkirt.new()
	sea.add_child(skirt)
	add_child(sea)
	return skirt


# The points of ring [param ring] (0 is the plane's edge), in order.
func _ring(skirt: SeaSkirt, ring: int) -> PackedVector3Array:
	var points: PackedVector3Array = skirt.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	@warning_ignore("integer_division")
	var around: int = points.size() / (skirt.rings + 1)
	return points.slice(ring * around, (ring + 1) * around)


# A point to the millimetre, to compare points made two ways.
func _key(point: Vector3) -> Vector3i:
	return Vector3i(roundi(point.x * 1000.0), roundi(point.y * 1000.0), roundi(point.z * 1000.0))
